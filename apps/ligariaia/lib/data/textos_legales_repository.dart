import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';

/// Procesos en los que se envía un texto legal (mismos códigos que el servidor).
const procesosTextoLegal = [
  'ALTA_JUGADOR',
  'INVITACION_TUTOR',
  'INSCRIPCION_LIGA',
  'USO_IMAGEN',
];

/// Texto legal de una escuela u organización.
class TextoLegal {
  const TextoLegal({
    required this.id,
    required this.titulo,
    required this.contenido,
    required this.proceso,
    required this.activo,
    required this.obligatorio,
    required this.version,
    this.aceptaciones = 0,
  });
  final String id, titulo, contenido, proceso;
  final bool activo, obligatorio;
  final int version, aceptaciones;

  factory TextoLegal.fromJson(Map<String, dynamic> j) => TextoLegal(
    id: j['id'] as String,
    titulo: j['titulo'] as String,
    contenido: j['contenido'] as String,
    proceso: j['proceso'] as String,
    activo: j['activo'] as bool,
    obligatorio: j['obligatorio'] as bool,
    version: j['version'] as int,
    aceptaciones: j['aceptaciones'] as int? ?? 0,
  );
}

/// Versión anterior de un texto (historial).
class TextoLegalVersion {
  const TextoLegalVersion({
    required this.version,
    required this.titulo,
    required this.contenido,
    required this.creadoEn,
  });
  final int version;
  final String titulo, contenido;
  final DateTime creadoEn;
}

/// Texto que un tutor tiene que aceptar para un jugador (nuevo o en una versión nueva).
class TextoPendiente {
  const TextoPendiente({
    required this.jugadorId,
    required this.jugadorNombre,
    required this.textoId,
    required this.titulo,
    required this.contenido,
    required this.proceso,
    required this.obligatorio,
    required this.version,
    required this.esNuevaVersion,
  });
  final String jugadorId, jugadorNombre, textoId, titulo, contenido, proceso;
  final bool obligatorio, esNuevaVersion;
  final int version;
}

abstract class TextosLegalesRepository {
  Future<List<TextoLegal>> listar(String orgId);
  Future<void> guardar(
    String orgId, {
    String? id,
    required String titulo,
    required String contenido,
    required String proceso,
    required bool activo,
    required bool obligatorio,
  });
  Future<void> cambiarActivo(String id, bool activo);
  Future<void> eliminar(String id);
  Future<List<TextoLegalVersion>> versiones(String id);
  Future<List<TextoPendiente>> pendientes({String? jugadorId, String? proceso});
  Future<void> aceptar(String jugadorId, String textoId, int version);
}

class ApiTextosLegalesRepository implements TextosLegalesRepository {
  ApiTextosLegalesRepository(this._api);
  final ApiClient _api;

  List<Map<String, dynamic>> _filas(dynamic r) =>
      (r as List).cast<Map<String, dynamic>>();

  @override
  Future<List<TextoLegal>> listar(String orgId) async => _filas(
    await _api.get('/api/organizaciones/$orgId/textos-legales'),
  ).map(TextoLegal.fromJson).toList();

  @override
  Future<void> guardar(
    String orgId, {
    String? id,
    required String titulo,
    required String contenido,
    required String proceso,
    required bool activo,
    required bool obligatorio,
  }) {
    final cuerpo = {
      'titulo': titulo,
      'contenido': contenido,
      'proceso': proceso,
      'activo': activo,
      'obligatorio': obligatorio,
    };
    return id == null
        ? _api.post('/api/organizaciones/$orgId/textos-legales', cuerpo)
        : _api.put('/api/textos-legales/$id', cuerpo);
  }

  @override
  Future<void> cambiarActivo(String id, bool activo) =>
      _api.put('/api/textos-legales/$id/activo', {'activo': activo});

  @override
  Future<void> eliminar(String id) => _api.delete('/api/textos-legales/$id');

  @override
  Future<List<TextoLegalVersion>> versiones(String id) async =>
      _filas(await _api.get('/api/textos-legales/$id/versiones'))
          .map(
            (r) => TextoLegalVersion(
              version: r['version'] as int,
              titulo: r['titulo'] as String,
              contenido: r['contenido'] as String,
              creadoEn: DateTime.parse(r['creadoEn'] as String).toLocal(),
            ),
          )
          .toList();

  @override
  Future<List<TextoPendiente>> pendientes({
    String? jugadorId,
    String? proceso,
  }) async =>
      _filas(
            await _api.get(
              '/api/textos-legales/pendientes',
              query: {'jugador': jugadorId, 'proceso': proceso},
            ),
          )
          .map(
            (r) => TextoPendiente(
              jugadorId: r['jugadorId'] as String,
              jugadorNombre: r['jugadorNombre'] as String,
              textoId: r['textoLegalId'] as String,
              titulo: r['titulo'] as String,
              contenido: r['contenido'] as String,
              proceso: r['proceso'] as String,
              obligatorio: r['obligatorio'] as bool,
              version: r['version'] as int,
              esNuevaVersion: r['esNuevaVersion'] as bool,
            ),
          )
          .toList();

  @override
  Future<void> aceptar(String jugadorId, String textoId, int version) =>
      _api.put('/api/jugadores/$jugadorId/textos-legales/$textoId', {
        'version': version,
      });
}

final textosLegalesRepositoryProvider = Provider<TextosLegalesRepository>(
  (ref) => ApiTextosLegalesRepository(ref.watch(apiProvider)),
);

/// Textos legales de una escuela u organización (para quien los gestiona).
final textosLegalesProvider = FutureProvider.autoDispose
    .family<List<TextoLegal>, String>(
      (ref, orgId) => ref.watch(textosLegalesRepositoryProvider).listar(orgId),
    );

/// Textos pendientes de aceptar de un jugador (de la versión vigente). Si falla, no se muestra nada.
final textosPendientesProvider = FutureProvider.autoDispose
    .family<List<TextoPendiente>, String>((ref, jugadorId) async {
      try {
        return await ref
            .watch(textosLegalesRepositoryProvider)
            .pendientes(jugadorId: jugadorId);
      } catch (_) {
        return const [];
      }
    });
