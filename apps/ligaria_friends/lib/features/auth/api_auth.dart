import 'dart:async';

import '../../core/api.dart';
import '../../core/idioma.dart';
import 'auth_repositorio.dart';

/// Autenticación contra la API .NET de Friends (correo + contraseña, JWT propio).
///
/// Es la autenticación de producción: la sesión es un JWT que `ApiClient` guarda y envía en cada petición.
class ApiAuth implements AuthRepositorio {
  ApiAuth(this._api);
  final ApiClient _api;

  final _recuperaciones = StreamController<void>.broadcast();
  ({String email, String token})? _enlace;

  @override
  bool get haySesion => _api.haySesion;

  @override
  Stream<bool> get sesion async* {
    yield haySesion;
    yield* _api.cambios;
  }

  @override
  Future<void> iniciarSesion({required String email, required String password}) => _traducir(() async {
    final r = await _api.post('/api/auth/login', {'email': email.trim(), 'password': password}) as Map<String, dynamic>;
    await _api.fijarToken(r['accessToken'] as String);
  });

  /// Siempre devuelve `true`: la API no exige confirmar el correo y deja la sesión iniciada.
  @override
  Future<bool> registrar({
    required String nombre,
    required String email,
    required String password,
    String? nombreTienda,
  }) => _traducir(() async {
    final r = await _api.post('/api/auth/registro', {
      'email': email.trim(),
      'password': password,
      'nombre': nombre.trim(),
      if (nombreTienda != null) 'nombreTienda': nombreTienda.trim(),
    }) as Map<String, dynamic>;
    await _api.fijarToken(r['accessToken'] as String);
    return true;
  });

  @override
  Future<TipoCuenta> tipoCuenta() => _traducir(() async {
    if (!haySesion) return TipoCuenta.jugador;
    final r = await _api.get('/api/auth/me') as Map<String, dynamic>;
    return r['tipoCuenta'] == 'TIENDA' ? TipoCuenta.tienda : TipoCuenta.jugador;
  });

  /// El servidor envía por correo un enlace a la app con `?email=…&token=…`.
  @override
  Future<void> recuperarPassword({required String email}) =>
      _traducir(() => _api.post('/api/auth/solicitar-reset', {'email': email.trim()}));

  @override
  Stream<void> get recuperacion => _recuperaciones.stream;

  /// Lo llama `main()` al abrirse la app desde el enlace del correo de recuperación.
  void abrirEnlaceRecuperacion(String email, String token) {
    _enlace = (email: email, token: token);
    _recuperaciones.add(null);
  }

  /// Con un enlace de recuperación pendiente fija la contraseña nueva; sin él, cambiar la contraseña de la
  /// sesión abierta exige la [actual].
  @override
  Future<void> cambiarPassword(String nueva, {String? actual}) => _traducir(() async {
    final e = _enlace;
    if (e != null) {
      await _api.post('/api/auth/restablecer-password', {'email': e.email, 'token': e.token, 'passwordNueva': nueva});
      _enlace = null;
    } else if (actual != null && actual.isNotEmpty && haySesion) {
      await _api.post('/api/auth/cambiar-password', {'passwordActual': actual, 'passwordNueva': nueva});
    } else {
      throw ApiException(400, l10nActual.errOperacionMsg('contraseña actual requerida'));
    }
  });

  @override
  Future<void> cerrarSesion() => _api.fijarToken(null);

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on AuthException {
      rethrow;
    } on ApiException catch (e) {
      throw AuthException(_mensaje(e));
    } catch (_) {
      throw AuthException(l10nActual.errConexion);
    }
  }

  String _mensaje(ApiException e) => switch (e.codigo) {
    'CREDENCIALES_INVALIDAS' => l10nActual.errCredenciales,
    'EMAIL_EXISTE' => l10nActual.errCuentaExiste,
    'PASSWORD_DEBIL' => l10nActual.errContrasenaDebil,
    'CUENTA_BLOQUEADA' => l10nActual.errDemasiadosIntentos,
    'CONEXION' => l10nActual.errConexion,
    _ => l10nActual.errOperacionMsg(e.mensaje),
  };
}
