import '../../../core/api.dart';
import '../../../core/idioma.dart';
import '../ligas/ligas_repositorio.dart';
import 'amistosos_repositorio.dart';

/// Amistosos contra la API .NET de Friends.
class ApiAmistosos implements AmistososRepositorio {
  ApiAmistosos(this._api);
  final ApiClient _api;

  @override
  Future<List<Amistoso>> amistosos(String? grupoId) => _traducir(() async {
    final filas = (await _api.get('/api/amistosos', query: {'grupoId': grupoId}) as List).cast<Map<String, dynamic>>();
    return [
      for (final f in filas)
        Amistoso(
          id: f['id'] as String,
          grupoId: f['grupoId'] as String?,
          deporte: Deporte.desde(f['deporte'] as String),
          local: (f['localNombre'] as String?) ?? 'Jugador',
          visitante: (f['visitanteNombre'] as String?) ?? 'Jugador',
          estado: f['estado'] as String,
          setsParaGanar: (f['setsParaGanar'] as num).toInt(),
          ganador: f['ganador'] as String?,
          resultado: f['resultado'] as String?,
          fechaHora: f['fechaHora'] == null ? null : DateTime.parse(f['fechaHora'] as String).toLocal(),
          lugar: f['lugar'] as String?,
        ),
    ];
  });

  @override
  Future<void> crear({
    String? grupoId,
    required Deporte deporte,
    required List<String> local,
    required List<String> visitante,
    required int setsParaGanar,
    DateTime? fechaHora,
    String? lugar,
  }) => _traducir(
    () => _api.post('/api/amistosos', {
      'grupoId': grupoId,
      'deporte': deporte.codigo,
      'local': local,
      'visitante': visitante,
      'setsParaGanar': setsParaGanar,
      'fechaHora': fechaHora?.toUtc().toIso8601String(),
      'lugar': lugar,
    }),
  );

  @override
  Future<void> registrarResultado(String amistosoId, List<List<int>> sets, {String? puntos}) async {
    await _traducir(
      () => _api.put('/api/amistosos/$amistosoId/resultado', {
        'sets': [
          for (final s in sets) {'local': s[0], 'visitante': s[1]},
        ],
      }),
    );
    if (puntos == null || puntos.isEmpty) return;
    try {
      await _api.put('/api/amistosos/$amistosoId/puntos', {'puntos': puntos});
    } on ApiException {
      // El resultado ya está guardado; sin los puntos solo faltan las estadísticas de puntos.
    }
  }

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw LigasException(e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje);
    }
  }
}
