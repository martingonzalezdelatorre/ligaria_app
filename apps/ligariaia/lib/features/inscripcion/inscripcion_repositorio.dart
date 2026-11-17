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

/// Acceso al servidor para la inscripción. Las pantallas dependen solo de esta interfaz (mock en tests).
/// Los borradores se guardan en servidor (cifrados): nunca en localStorage/sessionStorage.
abstract class InscripcionRepositorio {
  Future<ConfigFormulario> configuracion(String orgId);
  Future<BorradorRemoto?> obtenerBorrador(String orgId, String? jugadorId);
  Future<void> guardarBorrador(String orgId, String? jugadorId, int paso, Map<String, dynamic> datos);
  Future<void> borrarBorrador(String orgId, String? jugadorId);
  Future<ResultadoEnvio> enviar(Map<String, dynamic> payload);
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
