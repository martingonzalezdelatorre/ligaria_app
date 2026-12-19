import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';

const parentescos = ['Madre', 'Padre', 'Tutor legal', 'Otro familiar'];

/// Padre, madre o tutor de un jugador. `pendiente`: aún no ha creado su cuenta (se vincula al registrarse).
class TutorJugador {
  const TutorJugador({
    required this.nombre,
    required this.email,
    this.parentesco,
    this.telefono,
    this.pendiente = false,
  });
  final String nombre, email;
  final String? parentesco, telefono;
  final bool pendiente;
}

/// Datos para asociar un tutor (alta del alumno o después).
class TutorNuevo {
  const TutorNuevo({
    required this.nombre,
    required this.parentesco,
    required this.email,
    this.telefono = '',
  });
  final String nombre, parentesco, email, telefono;
  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'parentesco': parentesco,
    'email': email,
    'telefono': telefono,
  };
}

abstract class TutoresRepository {
  /// Da de alta al jugador y asocia a sus tutores en una sola operación.
  Future<void> crearJugador(
    String orgId,
    String nombre,
    String apellidos,
    DateTime nacimiento,
    List<TutorNuevo> tutores,
  );

  /// Asocia un tutor a un jugador existente. Devuelve 'vinculado' (ya tenía cuenta) o 'pendiente'.
  Future<String> anadirTutor(String jugadorId, TutorNuevo t);

  Future<Map<String, List<TutorJugador>>> tutoresDe(List<String> jugadorIds);

  /// Corrige los datos de un tutor cuya invitación sigue pendiente. Devuelve 'pendiente' o 'vinculado'.
  Future<String> editarTutorPendiente(
    String jugadorId,
    String emailActual,
    TutorNuevo t,
  );

  /// Envía por correo la invitación para crear cuenta a cada madre, padre o tutor con invitación pendiente.
  /// Devuelve true si todos los correos salieron; si falla no se pierde nada: la invitación sigue pendiente.
  Future<bool> enviarInvitaciones(String orgId, List<String> emails);

  /// Un tutor da de alta a su hijo o hija en la organización que le invitó.
  Future<void> anadirHijo(
    String orgId,
    String nombre,
    String apellidos,
    DateTime nacimiento,
    String parentesco,
  );

  /// Un tutor corrige los datos de su hijo o hija.
  ///
  /// [genero], [nivel] y [mano] opcionales: null los deja como están y vacío los borra.
  Future<void> editarHijo(
    String jugadorId,
    String nombre,
    String apellidos,
    DateTime nacimiento, {
    String? genero,
    String? nivel,
    String? mano,
  });

  /// Elimina la ficha de un hijo que nunca se ha usado.
  Future<void> borrarHijo(String jugadorId);
}

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Implementación sobre la API .NET.
class ApiTutoresRepository implements TutoresRepository {
  ApiTutoresRepository(this._api);
  final ApiClient _api;

  Map<String, dynamic> _tutor(TutorNuevo t) => {
    'nombre': t.nombre,
    'parentesco': t.parentesco,
    'email': t.email,
    'telefono': t.telefono,
  };

  Map<String, dynamic> _hijo(
    String nombre,
    String apellidos,
    DateTime nacimiento,
    String? parentesco,
  ) => {
    'nombre': nombre,
    'apellidos': apellidos,
    'fechaNacimiento': _iso(nacimiento),
    'parentesco': parentesco,
  };

  @override
  Future<void> crearJugador(
    String orgId,
    String nombre,
    String apellidos,
    DateTime nacimiento,
    List<TutorNuevo> tutores,
  ) => _api.post('/api/organizaciones/$orgId/jugadores-con-tutores', {
    'nombre': nombre,
    'apellidos': apellidos,
    'fechaNacimiento': _iso(nacimiento),
    'tutores': [for (final t in tutores) _tutor(t)],
  });

  @override
  Future<String> anadirTutor(String jugadorId, TutorNuevo t) async =>
      (await _api.post('/api/jugadores/$jugadorId/tutores', _tutor(t)))
          as String;

  @override
  Future<String> editarTutorPendiente(
    String jugadorId,
    String emailActual,
    TutorNuevo t,
  ) async =>
      (await _api.put('/api/jugadores/$jugadorId/tutores', {
            'emailActual': emailActual,
            'tutor': _tutor(t),
          }))
          as String;

  @override
  Future<Map<String, List<TutorJugador>>> tutoresDe(
    List<String> jugadorIds,
  ) async {
    if (jugadorIds.isEmpty) return {};
    final filas =
        (await _api.post('/api/tutores/consulta', {'jugadores': jugadorIds})
                as List)
            .cast<Map<String, dynamic>>();
    final m = <String, List<TutorJugador>>{};
    for (final f in filas) {
      (m[f['jugadorId'] as String] ??= []).add(
        TutorJugador(
          nombre: (f['nombre'] as String?) ?? '',
          email: (f['email'] as String?) ?? '',
          parentesco: f['parentesco'] as String?,
          telefono: f['telefono'] as String?,
          pendiente: f['estado'] == 'pendiente',
        ),
      );
    }
    return m;
  }

  @override
  Future<bool> enviarInvitaciones(String orgId, List<String> emails) async {
    if (emails.isEmpty) return true;
    try {
      final r = await _api.post(
        '/api/organizaciones/$orgId/invitaciones-familia',
        {'emails': emails},
      );
      return r is Map && r['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> anadirHijo(
    String orgId,
    String nombre,
    String apellidos,
    DateTime nacimiento,
    String parentesco,
  ) => _api.post(
    '/api/organizaciones/$orgId/hijos',
    _hijo(nombre, apellidos, nacimiento, parentesco),
  );

  @override
  Future<void> editarHijo(
    String jugadorId,
    String nombre,
    String apellidos,
    DateTime nacimiento, {
    String? genero,
    String? nivel,
    String? mano,
  }) => _api.put('/api/hijos/$jugadorId', {
    ..._hijo(nombre, apellidos, nacimiento, null),
    'genero': ?genero,
    'nivel': ?nivel,
    'manoDominante': ?mano,
  });

  @override
  Future<void> borrarHijo(String jugadorId) =>
      _api.delete('/api/hijos/$jugadorId');
}

final tutoresRepositoryProvider = Provider<TutoresRepository>(
  (ref) => ApiTutoresRepository(ref.watch(apiProvider)),
);
