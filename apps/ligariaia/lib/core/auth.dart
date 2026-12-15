import 'idioma.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';

/// Roles de la app. Se corresponden con `rol.codigo` de la base de datos (asignacion_rol):
/// ADMINISTRADOR → superadmin, ORGANIZADOR_LIGAS, ADMIN_ESCUELAS, ENTRENADOR, TUTOR, JUGADOR → alumno.
enum Rol {
  superadmin,
  organizadorLiga,
  adminEscuela,
  entrenador,
  alumno,
  tutor,
}

Rol rolDesdeDb(String v) => switch (v) {
  'ADMINISTRADOR' => Rol.superadmin,
  'ORGANIZADOR_LIGAS' => Rol.organizadorLiga,
  'ADMIN_ESCUELAS' => Rol.adminEscuela,
  'ENTRENADOR' => Rol.entrenador,
  'JUGADOR' => Rol.alumno,
  'TUTOR' => Rol.tutor,
  _ => throw ArgumentError('rol desconocido: $v'),
};

String rolADb(Rol r) => switch (r) {
  Rol.superadmin => 'ADMINISTRADOR',
  Rol.organizadorLiga => 'ORGANIZADOR_LIGAS',
  Rol.adminEscuela => 'ADMIN_ESCUELAS',
  Rol.entrenador => 'ENTRENADOR',
  Rol.alumno => 'JUGADOR',
  Rol.tutor => 'TUTOR',
};

String etiquetaRol(Rol r) => switch (r) {
  Rol.superadmin => l10nActual.rolSuperadmin,
  Rol.organizadorLiga => l10nActual.rolOrganizador,
  Rol.adminEscuela => l10nActual.rolAdminEscuela,
  Rol.entrenador => l10nActual.rolEntrenador,
  Rol.alumno => l10nActual.rolJugador,
  Rol.tutor => l10nActual.rolTutor,
};

/// Un rol del usuario en una organización (escuela, ayuntamiento o grupo de amigos).
/// `escuelaId`/`escuela` son el id y el nombre de la organización, sea del tipo que sea.
class Pertenencia {
  const Pertenencia({
    required this.escuelaId,
    required this.escuela,
    required this.rol,
    this.orgTipo,
    this.coorganizador = false,
  });
  final String? escuelaId; // null solo para el administrador de la plataforma
  final String? escuela;
  final Rol rol;
  final String? orgTipo; // ESCUELA | AYUNTAMIENTO | GRUPO_AMIGOS
  /// Solo gestiona algunas ligas de la organización (co-organizador): no crea ligas ni asigna organizadores.
  final bool coorganizador;
  bool get esAyuntamiento => orgTipo == 'AYUNTAMIENTO';
}

/// Acceso a autenticación y pertenencias; se sustituye por un falso en los tests.
abstract class AuthRepository {
  String? get userId;
  String? get email;
  Stream<String?> get cambios; // id de usuario o null
  Stream<void>
  get recuperacion; // se emite al abrir el enlace de «recuperar contraseña»
  Future<void> iniciarSesion(String email, String password);
  Future<void> enviarRecuperacion(String email);
  Future<void> cerrarSesion();

  /// Cambio desde la cuenta: exige la contraseña actual.
  Future<void> cambiarPassword(String actual, String nueva);

  /// Cambio desde el enlace del correo (lleva el correo y el token de un solo uso).
  Future<void> restablecerPassword(String nueva);
  Future<List<Pertenencia>> misPertenencias();
}

/// Datos del enlace de recuperación (`?email=…&token=…`) que abrió la app; los fija `main()`.
({String email, String token})? enlaceRecuperacion;

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api);
  final ApiClient _api;

  @override
  String? get userId => _api.haySesion ? _api.usuarioId : null;
  @override
  String? get email => _api.haySesion ? _api.email : null;
  @override
  Stream<String?> get cambios => _api.cambios;
  @override
  Stream<void> get recuperacion => const Stream.empty();

  @override
  Future<void> iniciarSesion(String email, String password) async {
    final r =
        await _api.post('/api/auth/login', {
              'email': email.trim(),
              'password': password,
            })
            as Map<String, dynamic>;
    await _api.fijarToken(r['accessToken'] as String);
  }

  /// El servidor envía por correo un enlace a la app con `?email=…&token=…`.
  @override
  Future<void> enviarRecuperacion(String email) =>
      _api.post('/api/auth/solicitar-reset', {'email': email.trim()});

  @override
  Future<void> cerrarSesion() => _api.fijarToken(null);

  @override
  Future<void> cambiarPassword(String actual, String nueva) => _api.post(
    '/api/auth/cambiar-password',
    {'passwordActual': actual, 'passwordNueva': nueva},
  );

  @override
  Future<void> restablecerPassword(String nueva) async {
    final e = enlaceRecuperacion;
    if (e == null) throw ApiException(400, 'Enlace de recuperación no válido.');
    await _api.post('/api/auth/restablecer-password', {
      'email': e.email,
      'token': e.token,
      'passwordNueva': nueva,
    });
  }

  @override
  Future<List<Pertenencia>> misPertenencias() async {
    final r = await _api.get('/api/auth/me') as Map<String, dynamic>;
    return [
      for (final f in (r['pertenencias'] as List).cast<Map<String, dynamic>>())
        Pertenencia(
          escuelaId: f['organizacionId'] as String?,
          escuela: f['organizacion'] as String?,
          rol: rolDesdeDb(f['rol'] as String),
          orgTipo: f['organizacionTipo'] as String?,
          coorganizador: f['coorganizador'] == true,
        ),
    ];
  }
}

/// Lo fija `main()` si la app se abrió desde el enlace de recuperación (el evento puede llegar antes
/// de que exista ningún listener).
bool recuperacionInicial = false;

/// `true` mientras el usuario viene de un enlace de recuperación y aún debe elegir contraseña nueva.
class RecuperacionNotifier extends Notifier<bool> {
  @override
  bool build() {
    final sub = ref
        .read(authRepositoryProvider)
        .recuperacion
        .listen((_) => state = true);
    ref.onDispose(sub.cancel);
    return recuperacionInicial;
  }

  void terminar() {
    enlaceRecuperacion = null;
    recuperacionInicial = false;
    state = false;
  }
}

final recuperacionProvider = NotifierProvider<RecuperacionNotifier, bool>(
  RecuperacionNotifier.new,
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ApiAuthRepository(ref.watch(apiProvider)),
);

/// Id del usuario autenticado (null si no hay sesión).
final sesionProvider = StreamProvider<String?>((ref) async* {
  final repo = ref.watch(authRepositoryProvider);
  yield repo.userId;
  yield* repo.cambios;
});

final pertenenciasProvider = FutureProvider<List<Pertenencia>>((ref) async {
  final uid = ref.watch(sesionProvider).value;
  if (uid == null) return const [];
  return ref.watch(authRepositoryProvider).misPertenencias();
});
