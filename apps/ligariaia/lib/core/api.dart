import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

/// Error devuelto por la API .NET (ProblemDetails): código de negocio, mensaje y estado HTTP.
class ApiException implements Exception {
  ApiException(this.status, this.mensaje, {this.codigo});
  final int status;
  final String mensaje;
  final String? codigo;
  @override
  String toString() =>
      'ApiException($status${codigo != null ? ' $codigo' : ''}): $mensaje';
}

/// Cliente HTTP de la API de Ligaria IA. Guarda el token JWT, lo envía en cada petición y avisa
/// cuando la sesión caduca (401) para que la app vuelva al login.
class ApiClient {
  ApiClient({http.Client? cliente, String? baseUrl})
    : _http = cliente ?? http.Client(),
      _base = (baseUrl ?? AppConfig.apiUrl).replaceAll(RegExp(r'/+$'), '');

  static const _clave = 'ligaria_token';
  final http.Client _http;
  final String _base;
  String? _token;
  final _sesion = StreamController<String?>.broadcast();

  String? get token => _token;
  bool get haySesion => _token != null && !_caducado(_token!);

  /// Emite el id de usuario (o null) cada vez que se inicia o se cierra la sesión.
  Stream<String?> get cambios => _sesion.stream;

  /// Recupera el token guardado de una sesión anterior.
  Future<void> cargar() async {
    final t = (await SharedPreferences.getInstance()).getString(_clave);
    _token = (t != null && !_caducado(t)) ? t : null;
  }

  Future<void> fijarToken(String? t) async {
    _token = t;
    final p = await SharedPreferences.getInstance();
    if (t == null) {
      await p.remove(_clave);
    } else {
      await p.setString(_clave, t);
    }
    _sesion.add(usuarioId);
  }

  Map<String, dynamic>? get _claims =>
      _token == null ? null : _decodificar(_token!);
  String? get usuarioId => _claims?['sub'] as String?;
  String? get email => _claims?['email'] as String?;

  static Map<String, dynamic>? _decodificar(String jwt) {
    try {
      final partes = jwt.split('.');
      final cuerpo = utf8.decode(
        base64Url.decode(base64Url.normalize(partes[1])),
      );
      return jsonDecode(cuerpo) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static bool _caducado(String jwt) {
    final exp = _decodificar(jwt)?['exp'];
    if (exp is! num) return true;
    return DateTime.now().millisecondsSinceEpoch ~/ 1000 >= exp.toInt();
  }

  Future<dynamic> get(String ruta, {Map<String, String?>? query}) =>
      _enviar('GET', ruta, query: query);
  Future<dynamic> post(String ruta, [Object? cuerpo]) =>
      _enviar('POST', ruta, cuerpo: cuerpo);
  Future<dynamic> put(String ruta, [Object? cuerpo]) =>
      _enviar('PUT', ruta, cuerpo: cuerpo);
  Future<dynamic> delete(String ruta) => _enviar('DELETE', ruta);

  Future<dynamic> _enviar(
    String metodo,
    String ruta, {
    Object? cuerpo,
    Map<String, String?>? query,
  }) async {
    final uri = Uri.parse('$_base$ruta').replace(
      queryParameters: query == null
          ? null
          : {
              for (final e in query.entries)
                if (e.value != null) e.key: e.value!,
            },
    );
    final req = http.Request(metodo, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (cuerpo != null) req.body = jsonEncode(cuerpo);

    final http.Response r;
    try {
      r = await http.Response.fromStream(
        await _http.send(req).timeout(const Duration(seconds: 30)),
      );
    } catch (_) {
      throw ApiException(
        0,
        'No se pudo conectar con el servidor.',
        codigo: 'CONEXION',
      );
    }
    if (r.statusCode == 401 && _token != null) await fijarToken(null);
    if (r.statusCode >= 200 && r.statusCode < 300) {
      if (r.body.isEmpty) return null;
      final texto = utf8.decode(r.bodyBytes);
      try {
        return jsonDecode(texto);
      } catch (_) {
        return texto; // respuestas de texto plano (p. ej. un estado como `vinculado`)
      }
    }
    String mensaje = 'Error ${r.statusCode}';
    String? codigo;
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      mensaje = (j['title'] ?? j['detail'] ?? mensaje).toString();
      codigo = (j['type'] ?? j['codigo'])?.toString();
    } catch (_) {}
    throw ApiException(r.statusCode, mensaje, codigo: codigo);
  }
}

/// Cliente único de la app (los tests lo sustituyen con `overrideWithValue`).
final apiProvider = Provider<ApiClient>((ref) => ApiClient());
