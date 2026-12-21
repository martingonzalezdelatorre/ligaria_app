import '../../../core/api.dart';
import '../../../core/idioma.dart';
import '../grupos/grupos_repositorio.dart';
import 'ligas_repositorio.dart';

/// Ligas contra la API .NET de Friends: participantes, calendario, partidos, resultados y clasificación.
class ApiLigas implements LigasRepositorio {
  ApiLigas(this._api);
  final ApiClient _api;

  @override
  String? get yo => _api.usuarioId;

  @override
  bool puedeGestionar(Liga l, Grupo g) => g.esAdmin;

  static List<Map<String, dynamic>> _lista(Object? o) => (o as List).cast<Map<String, dynamic>>();

  @override
  Future<List<Liga>> ligas(String grupoId) => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/grupos/$grupoId/ligas')))
      Liga(
        id: f['id'] as String,
        grupoId: f['grupoId'] as String,
        nombre: f['nombre'] as String,
        deporte: Deporte.desde(f['deporte'] as String),
        modalidad: Modalidad.desde(f['modalidad'] as String),
        estado: f['estado'] as String,
        setsParaGanar: (f['setsParaGanar'] as num).toInt(),
        participantes: (f['participantes'] as num).toInt(),
        partidos: (f['partidos'] as num).toInt(),
        jugados: (f['partidosJugados'] as num).toInt(),
        creadoPor: f['creadoPor'] as String,
        puntosJuego: (f['puntosJuego'] as num?)?.toInt() ?? 11,
      ),
  ]);

  @override
  Future<void> crearLiga({
    required String grupoId,
    required String nombre,
    required Deporte deporte,
    required Modalidad modalidad,
    required int setsParaGanar,
    int puntosJuego = 11,
  }) => _traducir(
    () => _api.post('/api/grupos/$grupoId/ligas', {
      'nombre': nombre.trim(),
      'deporte': deporte.codigo,
      'modalidad': modalidad.codigo,
      'setsParaGanar': setsParaGanar,
      if (deporte == Deporte.pickleball) 'puntosJuego': puntosJuego,
    }),
  );

  @override
  Future<List<Participante>> participantes(String ligaId) => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/ligas/$ligaId/participantes')))
      Participante(id: f['id'] as String, nombre: f['nombre'] as String),
  ]);

  @override
  Future<Set<String>> jugadoresInscritos(String ligaId) =>
      _traducir(() async => ((await _api.get('/api/ligas/$ligaId/jugadores-inscritos')) as List).cast<String>().toSet());

  @override
  Future<void> agregarParticipante({
    required String ligaId,
    required String nombre,
    required List<String> usuarios,
  }) => _traducir(() => _api.post('/api/ligas/$ligaId/participantes', {'nombre': nombre.trim(), 'usuarios': usuarios}));

  @override
  Future<void> quitarParticipante(String participanteId) => _traducir(() => _api.delete('/api/participantes/$participanteId'));

  @override
  Future<int> generarCalendario(String ligaId) =>
      _traducir(() async => ((await _api.post('/api/ligas/$ligaId/calendario') as Map<String, dynamic>)['partidos'] as num).toInt());

  @override
  Future<List<PartidoLiga>> partidos(String ligaId) => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/ligas/$ligaId/partidos')))
      PartidoLiga(
        id: f['id'] as String,
        ronda: (f['ronda'] as num).toInt(),
        localNombre: f['localNombre'] as String,
        visitanteNombre: f['visitanteNombre'] as String,
        estado: f['estado'] as String,
        ganador: f['ganador'] as String?,
        resultado: f['resultado'] as String?,
        fechaHora: f['fechaHora'] == null ? null : DateTime.parse(f['fechaHora'] as String).toLocal(),
        lugar: f['lugar'] as String?,
        incidencia: f['incidencia'] as String?,
      ),
  ]);

  @override
  // El orden lo decide la API: en pickleball el desempate es por enfrentamientos directos.
  Future<List<FilaClasificacion>> clasificacion(String ligaId) => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/ligas/$ligaId/clasificacion')))
      FilaClasificacion(
        nombre: f['nombre'] as String,
        pj: (f['pj'] as num).toInt(),
        pg: (f['pg'] as num).toInt(),
        pp: (f['pp'] as num).toInt(),
        difSets: (f['difSets'] as num).toInt(),
        difJuegos: (f['difJuegos'] as num).toInt(),
        puntos: (f['puntos'] as num).toInt(),
      ),
  ]);

  @override
  Future<void> crearPartido({
    required String ligaId,
    required String localId,
    required String visitanteId,
    DateTime? fechaHora,
    String? lugar,
  }) => _traducir(() async {
    if (localId == visitanteId) throw LigasException(l10nActual.errParticipantesDistintos);
    await _api.post('/api/ligas/$ligaId/partidos', {
      'localId': localId,
      'visitanteId': visitanteId,
      'fechaHora': fechaHora?.toUtc().toIso8601String(),
      'lugar': (lugar?.trim().isEmpty ?? true) ? null : lugar!.trim(),
    });
  });

  @override
  Future<void> registrarResultado(String partidoId, List<List<int>> sets, {String? puntos, Incidencia? incidencia}) async {
    await _traducir(
      () => _api.put('/api/partidos/$partidoId/resultado', {
        'sets': [
          for (final s in sets) {'local': s[0], 'visitante': s[1]},
        ],
        if (incidencia != null) ...{
          'incidencia': incidencia.tipo,
          'ausente': incidencia.ausente,
          'justificada': incidencia.justificada,
        },
      }),
    );
    if (puntos == null || puntos.isEmpty) return;
    try {
      await _api.put('/api/partidos/$partidoId/puntos', {'puntos': puntos});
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
