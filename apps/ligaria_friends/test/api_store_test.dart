import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligaria_friends/core/api.dart';
import 'package:ligaria_friends/features/jugador/store/api_store.dart';
import 'package:ligaria_friends/features/jugador/store/como_llegar.dart';
import 'package:ligaria_friends/features/tienda/api_tienda.dart';
import 'package:ligaria_friends/features/tienda/tienda_repositorio.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt() {
  String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
  return '${b64({'alg': 'HS256'})}.${b64({'sub': 'yo-id', 'exp': exp})}.firma';
}

String _cuerpo(http.Request r) => jsonEncode(jsonDecode(r.body));
http.Response _json(Object? o, [int status = 200]) => http.Response(jsonEncode(o), status, headers: {'content-type': 'application/json'});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ApiClient> cliente(Future<http.Response> Function(http.Request) h, List<http.Request> log) async {
    final c = ApiClient(baseUrl: 'http://api.test', cliente: MockClient((r) async { log.add(r); return h(r); }));
    await c.fijarToken(_jwt());
    return c;
  }

  const pedido = {
    'id': 'p1', 'comercio': 'Shop', 'producto': 'Pelotas', 'cantidad': 4, 'precioUnitario': 6.5, 'nota': 'sábado',
    'estado': 'PENDIENTE', 'createdAt': '2026-06-01T10:00:00+00:00', 'solicitante': 'Ana', 'email': 'ana@x.es',
  };

  group('ApiStore', () {
    test('comercios, productos y pistas', () async {
      final log = <http.Request>[];
      final api = ApiStore(await cliente((r) async {
        if (r.url.path.endsWith('comercios')) return _json([{'id': 'c1', 'nombre': 'Club', 'tipo': 'CLUB', 'descripcion': null, 'ciudad': 'Madrid'}]);
        if (r.url.path.endsWith('productos')) return _json([{'id': 'p', 'comercioId': 'c1', 'nombre': 'Pala', 'precio': 129.9, 'categoria': 'Palas', 'descripcion': null, 'imagenUrl': 'https://x/a.png'}]);
        return _json([{'id': 'k', 'comercioId': 'c1', 'nombre': 'Pista 1', 'deporte': 'Pádel', 'precioHora': 24, 'cubierta': true}]);
      }, log));
      final c = (await api.comercios()).single;
      expect((c.nombre, c.tipo, c.ciudad), ('Club', TipoComercio.club, 'Madrid'));
      final p = (await api.productos('c1')).single;
      expect((p.nombre, p.precio, p.imagenUrl), ('Pala', 129.9, 'https://x/a.png'));
      final k = (await api.pistas('c1')).single;
      expect((k.nombre, k.precioHora, k.cubierta), ('Pista 1', 24.0, true));
      expect(log.map((r) => r.url.path), ['/api/store/comercios', '/api/store/comercios/c1/productos', '/api/store/comercios/c1/pistas']);
    });

    test('turnos pide el día y devuelve horas locales, precio y si está libre', () async {
      final log = <http.Request>[];
      final api = ApiStore(await cliente((r) async => _json([
        {'inicio': '2026-06-01T16:00:00+00:00', 'fin': '2026-06-01T17:30:00+00:00', 'precio': 30, 'estado': 'LIBRE'},
        {'inicio': '2026-06-01T17:30:00+00:00', 'fin': '2026-06-01T19:00:00+00:00', 'precio': 36.5, 'estado': 'RESERVADA'},
      ]), log));
      final r = await api.turnos('k1', DateTime(2026, 6, 1, 9));
      expect(log.single.url.path, '/api/store/pistas/k1/disponibilidad');
      expect(log.single.url.queryParameters['fecha'], '2026-06-01');
      expect(r.map((t) => (t.inicio.toUtc(), t.precio, t.libre)), [
        (DateTime.utc(2026, 6, 1, 16), 30.0, true),
        (DateTime.utc(2026, 6, 1, 17, 30), 36.5, false),
      ]);
    });

    test('cómo llegar usa el punto del mapa y, si falta, la dirección', () {
      expect(enlaceComoLlegar((latitud: 40.4, longitud: -3.7), 'Calle Mayor 1')!.queryParameters['destination'], '40.4,-3.7');
      expect(enlaceComoLlegar(null, 'Calle Mayor 1')!.queryParameters['destination'], 'Calle Mayor 1');
      expect(enlaceComoLlegar(null, '  '), isNull);
    });

    test('reservar, listar y cancelar reservas', () async {
      final log = <http.Request>[];
      final api = ApiStore(await cliente((r) async {
        if (r.method == 'GET') return _json([{'id': 'r1', 'pista': 'Pista 1', 'club': 'Club', 'inicio': '2026-06-02T16:00:00+00:00', 'precio': 24}]);
        return r.method == 'DELETE' ? http.Response('', 204) : _json({'id': 'nueva'});
      }, log));
      await api.reservar('k1', DateTime.utc(2026, 6, 2, 16));
      expect(_cuerpo(log.last), jsonEncode({'pistaId': 'k1', 'inicio': '2026-06-02T16:00:00.000Z'}));
      final r = (await api.misReservas()).single;
      expect((r.id, r.pista, r.club, r.precio, r.inicio.toUtc()), ('r1', 'Pista 1', 'Club', 24.0, DateTime.utc(2026, 6, 2, 16)));
      await api.cancelar('r1');
      expect((log.last.method, log.last.url.path), ('DELETE', '/api/store/reservas/r1'));
    });

    test('solicitar, ver y cancelar pedidos', () async {
      final log = <http.Request>[];
      final api = ApiStore(await cliente((r) async => r.method == 'GET' ? _json([pedido]) : r.method == 'PUT' ? http.Response('', 204) : _json({'id': 'x'}), log));
      await api.solicitar('prod1', 3, nota: 'hola');
      expect(_cuerpo(log.last), jsonEncode({'productoId': 'prod1', 'cantidad': 3, 'nota': 'hola'}));
      final p = (await api.misPedidos()).single;
      expect((p.producto, p.cantidad, p.precioUnitario, p.estado, p.total), ('Pelotas', 4, 6.5, EstadoPedido.pendiente, 26.0));
      await api.cancelarPedido('p1');
      expect((log.last.method, log.last.url.path, _cuerpo(log.last)), ('PUT', '/api/store/pedidos/p1/estado', jsonEncode({'estado': 'CANCELADO'})));
    });

    test('un error del servidor sale como StoreException con su mensaje', () async {
      final api = ApiStore(await cliente((r) async => _json({'title': 'Esa hora ya está reservada.', 'type': 'HORA_RESERVADA'}, 409), []));
      expect(() => api.reservar('k1', DateTime.utc(2026, 6, 2, 16)), throwsA(isA<StoreException>().having((e) => e.mensaje, 'mensaje', 'Esa hora ya está reservada.')));
    });
  });

  group('ApiTienda', () {
    test('mi tienda y su catálogo', () async {
      final log = <http.Request>[];
      final api = ApiTienda(await cliente((r) async => r.url.path.endsWith('productos')
          ? _json([{'id': 'p', 'comercioId': 'c1', 'nombre': 'Pala', 'precio': 99, 'categoria': null, 'descripcion': null, 'imagenUrl': null}])
          : _json({'id': 'c1', 'nombre': 'Shop', 'tipo': 'TIENDA', 'descripcion': null, 'ciudad': null}), log));
      expect((await api.miTienda()).nombre, 'Shop');
      expect((await api.productos()).single.precio, 99.0);
    });

    test('guardar crea (POST) o actualiza (PUT) y limpia los campos vacíos', () async {
      final log = <http.Request>[];
      final api = ApiTienda(await cliente((r) async => r.method == 'POST' ? _json({'id': 'n'}) : http.Response('', 204), log));
      await api.guardarProducto(nombre: ' Pala ', precio: 10, categoria: '  ', descripcion: 'x');
      expect((log.last.method, log.last.url.path, _cuerpo(log.last)), ('POST', '/api/mi-tienda/productos', jsonEncode({'nombre': 'Pala', 'precio': 10.0, 'categoria': null, 'descripcion': 'x', 'imagenUrl': null})));
      await api.guardarProducto(id: 'p1', nombre: 'Pala', precio: 12);
      expect((log.last.method, log.last.url.path), ('PUT', '/api/mi-tienda/productos/p1'));
      await api.eliminarProducto('p1');
      expect((log.last.method, log.last.url.path), ('DELETE', '/api/mi-tienda/productos/p1'));
    });

    test('pedidos recibidos con datos del solicitante y cambio de estado', () async {
      final log = <http.Request>[];
      final api = ApiTienda(await cliente((r) async => r.method == 'GET' ? _json([pedido]) : http.Response('', 204), log));
      final p = (await api.pedidosRecibidos()).single;
      expect((p.solicitante, p.email, p.estado), ('Ana', 'ana@x.es', EstadoPedido.pendiente));
      await api.cambiarEstado('p1', EstadoPedido.confirmado);
      expect((log.last.url.path, _cuerpo(log.last)), ('/api/store/pedidos/p1/estado', jsonEncode({'estado': 'CONFIRMADO'})));
    });

    test('sin tienda asociada el error llega con el mensaje del servidor', () async {
      final api = ApiTienda(await cliente((r) async => _json({'title': 'Tu cuenta no tiene una tienda asociada.', 'type': 'NO_ENCONTRADO'}, 404), []));
      expect(() => api.miTienda(), throwsA(isA<StoreException>().having((e) => e.mensaje, 'mensaje', contains('tienda'))));
    });
  });
}
