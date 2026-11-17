import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ligaria_inscripcion/ligaria_inscripcion.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Texto legal versionado definido por la escuela (placeholder revisado por un DPO o abogado).
class TextoLegal {
  const TextoLegal({required this.tipo, required this.version, required this.contenido});
  final String tipo;
  final int version;
  final String contenido;
}

/// Configuración de la escuela que condiciona el formulario.
class ConfigFormulario {
  const ConfigFormulario({this.exencionActiva = false, this.textos = const {}});
  final bool exencionActiva;
  final Map<String, TextoLegal> textos; // por tipo; la versión más reciente

  static String claveDe(TipoConsentimiento t) => switch (t) {
        TipoConsentimiento.tratamientoDatos => 'TRATAMIENTO_DATOS',
        TipoConsentimiento.datosSalud => 'DATOS_SALUD',
        TipoConsentimiento.reglamentoCondiciones => 'REGLAMENTO_CONDICIONES',
        TipoConsentimiento.imagenWeb => 'IMAGEN_WEB',
        TipoConsentimiento.imagenRedes => 'IMAGEN_REDES',
        TipoConsentimiento.imagenCarteleria => 'IMAGEN_CARTELERIA',
        TipoConsentimiento.atencionMedicaUrgencia => 'ATENCION_MEDICA_URGENCIA',
        TipoConsentimiento.salidaRecogida => 'SALIDA_RECOGIDA',
        TipoConsentimiento.comunicacionesComerciales => 'COMUNICACIONES_COMERCIALES',
        TipoConsentimiento.exencionResponsabilidad => 'EXENCION_RESPONSABILIDAD',
      };

  TextoLegal? texto(TipoConsentimiento t) => textos[claveDe(t)];
  TextoLegal? get infoPrimeraCapa => textos['INFO_PRIMERA_CAPA'];
  TextoLegal? get aviso14 => textos['AVISO_14_MAS'];

  /// Versión vigente de cada consentimiento que tiene texto definido.
  Map<TipoConsentimiento, int> get versiones => {
        for (final t in TipoConsentimiento.values)
          if (texto(t) != null) t: texto(t)!.version,
      };
}

class BorradorRemoto {
  const BorradorRemoto({required this.datos, required this.paso, this.expiraEn});
  final Map<String, dynamic> datos;
  final int paso;
  final DateTime? expiraEn;
}

/// Resultado de enviar la inscripción. `errores` son pares campo:código (nunca valores).
class ResultadoEnvio {
  const ResultadoEnvio.ok() : ok = true, codigo = null, errores = const [];
  const ResultadoEnvio.fallo(this.codigo, [this.errores = const []]) : ok = false;
  final bool ok;
  final String? codigo;
  final List<Incidencia> errores;
}

/// Fila de «mis inscripciones» (sin datos sensibles): la ve el tutor de sus alumnos y la administración de su escuela.
class InscripcionResumen {
  const InscripcionResumen({
    required this.id, required this.orgId, required this.jugadorId, required this.nombre, required this.apellidos,
    required this.temporada, required this.estado, this.nivel, this.grupoId, this.grupo, this.numeroAlumno,
  });
  final String id, orgId, jugadorId, nombre, apellidos, temporada, estado;
  final String? nivel, grupoId, grupo;
  final int? numeroAlumno;
  String get nombreCompleto => '$nombre $apellidos'.trim();
}

/// Inscripción completa (con salud e IBAN descifrados por el servidor) para editarla.
class InscripcionCargada {
  const InscripcionCargada({required this.id, required this.estado, required this.datos});
  final String id, estado;
  final Map<String, dynamic> datos;
}

/// Alumno de un grupo del entrenador: solo nombre, nivel y grupo.
class AlumnoEntrenador {
  const AlumnoEntrenador({required this.inscripcionId, required this.nombre, required this.apellidos, this.nivel, this.grupo});
  final String inscripcionId, nombre, apellidos;
  final String? nivel, grupo;
  String get nombreCompleto => '$nombre $apellidos'.trim();
}

/// Lo ÚNICO que el servidor entrega al entrenador de un alumno: nivel, grupo, alergias y contacto de emergencia.
class FichaEntrenador {
  const FichaEntrenador({
    required this.nombre, required this.apellidos, this.nivel, this.grupo, this.alergias,
    this.contactoNombre, this.contactoTelefono, this.contactoParentesco,
  });
  final String nombre, apellidos;
  final String? nivel, grupo, alergias, contactoNombre, contactoTelefono, contactoParentesco;
}

/// Acceso al servidor para la inscripción. Las pantallas dependen solo de esta interfaz (mock en tests).
/// Los borradores se guardan en servidor (cifrados): nunca en localStorage/sessionStorage.
abstract class InscripcionRepositorio {
  Future<ConfigFormulario> configuracion(String orgId);
  Future<BorradorRemoto?> obtenerBorrador(String orgId, String? jugadorId);
  Future<void> guardarBorrador(String orgId, String? jugadorId, int paso, Map<String, dynamic> datos);
  Future<void> borrarBorrador(String orgId, String? jugadorId);
  Future<ResultadoEnvio> enviar(Map<String, dynamic> payload);

  // ── Roles (el filtrado lo hace el servidor) ──
  Future<List<InscripcionResumen>> misInscripciones();
  Future<InscripcionCargada> cargarInscripcion(String inscripcionId);
  /// Solo administración (la política de BD lo exige): estado y grupo. [grupoEquipoId] null quita el grupo.
  Future<void> actualizarAdministracion(String inscripcionId, {String? estado, bool cambiarGrupo = false, String? grupoEquipoId});
  Future<List<AlumnoEntrenador>> misAlumnosEntrenador();
  Future<FichaEntrenador> fichaEntrenador(String inscripcionId);
  // derechos del interesado (el permiso y el modo de supresión los decide el servidor)
  Future<Map<String, dynamic>> exportarAlumno(String jugadorId);
  /// Devuelve el modo aplicado: `ANONIMIZADO` (se conserva lo mínimo por plazo legal) o `ELIMINADO`.
  Future<String> suprimirAlumno(String jugadorId);
}

final inscripcionRepositorioProvider = Provider<InscripcionRepositorio>((ref) => SupabaseInscripcionRepositorio());

class SupabaseInscripcionRepositorio implements InscripcionRepositorio {
  SupabaseClient get _c => Supabase.instance.client;

  @override
  Future<ConfigFormulario> configuracion(String orgId) async {
    final cfg = await _c.from('config_escuela').select('exencion_activa').eq('organizacion_id', orgId).maybeSingle();
    final filas = await _c.from('texto_legal_version').select('tipo, version, contenido').eq('organizacion_id', orgId);
    final textos = <String, TextoLegal>{};
    for (final f in filas) {
      final t = TextoLegal(tipo: f['tipo'] as String, version: f['version'] as int, contenido: f['contenido'] as String);
      if ((textos[t.tipo]?.version ?? 0) < t.version) textos[t.tipo] = t;
    }
    return ConfigFormulario(exencionActiva: cfg?['exencion_activa'] == true, textos: textos);
  }

  Future<Map<String, dynamic>> _borrador(Map<String, dynamic> body) async {
    final r = await _c.functions.invoke('borrador-inscripcion', body: body);
    return (r.data as Map).cast<String, dynamic>();
  }

  @override
  Future<BorradorRemoto?> obtenerBorrador(String orgId, String? jugadorId) async {
    final r = await _borrador({'accion': 'obtener', 'organizacion_id': orgId, 'jugador_id': jugadorId});
    final b = r['borrador'];
    if (b is! Map) return null;
    return BorradorRemoto(
      datos: (b['datos'] as Map).cast<String, dynamic>(),
      paso: b['paso'] as int,
      expiraEn: DateTime.tryParse('${b['expira_en']}'),
    );
  }

  @override
  Future<void> guardarBorrador(String orgId, String? jugadorId, int paso, Map<String, dynamic> datos) =>
      _borrador({'accion': 'guardar', 'organizacion_id': orgId, 'jugador_id': jugadorId, 'paso': paso, 'datos': datos});

  @override
  Future<void> borrarBorrador(String orgId, String? jugadorId) =>
      _borrador({'accion': 'borrar', 'organizacion_id': orgId, 'jugador_id': jugadorId});

  @override
  Future<List<InscripcionResumen>> misInscripciones() async {
    final filas = await _c.from('v_mis_inscripciones').select().order('apellidos');
    return [
      for (final f in filas)
        InscripcionResumen(
          id: f['id'] as String, orgId: f['organizacion_id'] as String, jugadorId: f['jugador_id'] as String,
          nombre: f['nombre'] as String, apellidos: (f['apellidos'] as String?) ?? '', temporada: f['temporada'] as String,
          estado: f['estado'] as String, nivel: f['nivel'] as String?, grupoId: f['grupo_equipo_id'] as String?,
          grupo: f['grupo'] as String?, numeroAlumno: f['numero_alumno'] as int?,
        ),
    ];
  }

  @override
  Future<InscripcionCargada> cargarInscripcion(String inscripcionId) async {
    final r = await _c.functions.invoke('leer-inscripcion', body: {'inscripcion_id': inscripcionId});
    final m = (r.data as Map).cast<String, dynamic>();
    return InscripcionCargada(id: m['inscripcion_id'] as String, estado: m['estado'] as String, datos: (m['datos'] as Map).cast<String, dynamic>());
  }

  @override
  Future<void> actualizarAdministracion(String inscripcionId, {String? estado, bool cambiarGrupo = false, String? grupoEquipoId}) async {
    final cambios = <String, dynamic>{'estado': ?estado, if (cambiarGrupo) 'grupo_equipo_id': grupoEquipoId};
    if (cambios.isEmpty) return;
    final r = await _c.from('inscripcion_escuela').update(cambios).eq('id', inscripcionId).select('id');
    if (r.isEmpty) throw StateError('SIN_PERMISO'); // RLS: sin permiso no actualiza ninguna fila
  }

  @override
  Future<List<AlumnoEntrenador>> misAlumnosEntrenador() async {
    final filas = await _c.rpc('mis_alumnos_entrenador') as List;
    return [
      for (final f in filas.cast<Map<String, dynamic>>())
        AlumnoEntrenador(
          inscripcionId: f['inscripcion_id'] as String, nombre: f['nombre'] as String,
          apellidos: (f['apellidos'] as String?) ?? '', nivel: f['nivel'] as String?, grupo: f['grupo'] as String?,
        ),
    ];
  }

  @override
  Future<FichaEntrenador> fichaEntrenador(String inscripcionId) async {
    final r = await _c.functions.invoke('leer-inscripcion', body: {'inscripcion_id': inscripcionId});
    final m = (r.data as Map).cast<String, dynamic>();
    final al = m['alergias'];
    final contacto = (m['contacto_emergencia'] as Map?)?.cast<String, dynamic>() ?? const {};
    return FichaEntrenador(
      nombre: m['nombre'] as String, apellidos: (m['apellidos'] as String?) ?? '', nivel: m['nivel'] as String?, grupo: m['grupo'] as String?,
      alergias: al is Map ? (al['ninguna'] == true ? 'Ninguna' : al['texto'] as String?) : null,
      contactoNombre: contacto['nombre'] as String?, contactoTelefono: contacto['telefono'] as String?,
      contactoParentesco: contacto['parentesco'] as String?,
    );
  }

  @override
  Future<Map<String, dynamic>> exportarAlumno(String jugadorId) async {
    final r = await _c.functions.invoke('derechos-alumno', body: {'accion': 'EXPORTAR', 'jugador_id': jugadorId});
    return (r.data as Map).cast<String, dynamic>();
  }

  @override
  Future<String> suprimirAlumno(String jugadorId) async {
    final r = await _c.functions.invoke('derechos-alumno', body: {'accion': 'SUPRIMIR', 'jugador_id': jugadorId});
    return (r.data as Map)['modo'] as String;
  }

  @override
  Future<ResultadoEnvio> enviar(Map<String, dynamic> payload) async {
    try {
      await _c.functions.invoke('guardar-inscripcion', body: payload);
      return const ResultadoEnvio.ok();
    } on FunctionException catch (e) {
      final d = e.details;
      if (d is Map) {
        final errores = [
          for (final x in (d['errores'] as List? ?? const []).whereType<Map>())
            Incidencia('${x['campo']}', '${x['codigo']}', x['severidad'] == 'aviso' ? Severidad.aviso : Severidad.error),
        ];
        return ResultadoEnvio.fallo('${d['error'] ?? 'ERROR_INTERNO'}', errores);
      }
      return const ResultadoEnvio.fallo('ERROR_INTERNO');
    }
  }
}
