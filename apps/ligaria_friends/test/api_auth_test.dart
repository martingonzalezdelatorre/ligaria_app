import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligaria_friends/core/api.dart';
import 'package:ligaria_friends/features/auth/api_auth.dart';
import 'package:ligaria_friends/features/auth/auth_repositorio.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt({int minutos = 60}) {
  String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final exp = DateTime.now().add(Duration(minutes: minutos)).millisecondsSinceEpoch ~/ 1000;
  return '${b64({'alg': 'HS256'})}.${b64({'sub': 'u1', 'exp': exp})}.firma';
}

http.Response _json(Object o, [int status = 200]) =>
    http.Response(jsonEncode(o), status, headers: {'content-type': 'application/json'});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ApiAuth auth(Future<http.Response> Function(http.Request) h, [List<http.Request>? log]) => ApiAuth(
    ApiClient(baseUrl: 'http://api.test', cliente: MockClient((r) async { log?.add(r); return h(r); }) ),
  );

  test('iniciar sesión guarda el token, lo envía después y cerrar sesión lo borra', () async {
    final log = <http.Request>[];
    final a = auth((r) async {
      if (r.url.path == '/api/auth/login') return _json({'accessToken': _jwt(), 'expiraEn': '2030-01-01T00:00:00Z'});
      return _json({'id': 'u1', 'email': 'a@x.es', 'tipoCuenta': 'TIENDA'});
    }, log);
    expect(a.haySesion, isFalse);
    await a.iniciarSesion(email: ' a@x.es ', password: 'Clave1234');
    expect(jsonDecode(log.first.body), {'email': 'a@x.es', 'password': 'Clave1234'});
    expect(a.haySesion, isTrue);
    expect(await a.tipoCuenta(), TipoCuenta.tienda);
    expect(log.last.headers['Authorization'], startsWith('Bearer '));
    await a.cerrarSesion();
    expect(a.haySesion, isFalse);
  });

  test('registrar envía el nombre de la tienda solo en cuentas de tienda y deja la sesión abierta', () async {
    final log = <http.Request>[];
    final a = auth((r) async => _json({'accessToken': _jwt()}), log);
    expect(await a.registrar(nombre: 'Ana', email: 'a@x.es', password: 'Clave1234'), isTrue);
    expect(jsonDecode(log.last.body).containsKey('nombreTienda'), isFalse);
    expect(await a.registrar(nombre: 'Ana', email: 'b@x.es', password: 'Clave1234', nombreTienda: ' Mi tienda '), isTrue);
    expect(jsonDecode(log.last.body)['nombreTienda'], 'Mi tienda');
    expect(a.haySesion, isTrue);
  });

  test('los errores de la API se traducen a AuthException', () async {
    final a = auth((r) async => _json({'type': 'CREDENCIALES_INVALIDAS', 'title': 'Correo o contraseña incorrectos.', 'status': 401}, 401));
    await expectLater(a.iniciarSesion(email: 'a@x.es', password: 'mal'), throwsA(isA<AuthException>()));
    final b = auth((r) async => throw Exception('sin red'));
    await expectLater(b.iniciarSesion(email: 'a@x.es', password: 'x'), throwsA(isA<AuthException>()));
  });

  test('la recuperación usa el correo y el token del enlace', () async {
    final log = <http.Request>[];
    final a = auth((r) async => http.Response('', 204), log);
    await a.recuperarPassword(email: ' a@x.es ');
    expect(log.last.url.path, '/api/auth/solicitar-reset');
    expect(jsonDecode(log.last.body), {'email': 'a@x.es'});
    await expectLater(a.cambiarPassword('Nueva12345'), throwsA(isA<AuthException>())); // sin enlace no se puede
    final emitido = a.recuperacion.first;
    a.abrirEnlaceRecuperacion('a@x.es', 'tok');
    await emitido;
    await a.cambiarPassword('Nueva12345');
    expect(log.last.url.path, '/api/auth/restablecer-password');
    expect(jsonDecode(log.last.body), {'email': 'a@x.es', 'token': 'tok', 'passwordNueva': 'Nueva12345'});
  });

  test('con la sesión abierta, cambiar la contraseña exige la actual', () async {
    final log = <http.Request>[];
    var n = 0;
    final a = auth((r) async => n++ == 0 ? _json({'accessToken': _jwt()}) : http.Response('', 204), log);
    await a.iniciarSesion(email: 'a@x.es', password: 'Clave1234');
    await expectLater(a.cambiarPassword('Nueva12345'), throwsA(isA<AuthException>()));
    await a.cambiarPassword('Nueva12345', actual: 'Clave1234');
    expect(log.last.url.path, '/api/auth/cambiar-password');
    expect(jsonDecode(log.last.body), {'passwordActual': 'Clave1234', 'passwordNueva': 'Nueva12345'});
  });

  test('un 401 cierra la sesión local', () async {
    var n = 0;
    final a = auth((r) async => n++ == 0 ? _json({'accessToken': _jwt()}) : _json({'title': 'x', 'type': 'NO_AUTORIZADO'}, 401));
    await a.iniciarSesion(email: 'a@x.es', password: 'Clave1234');
    await expectLater(a.tipoCuenta(), throwsA(isA<AuthException>()));
    expect(a.haySesion, isFalse);
  });
}
