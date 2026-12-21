import '../../../core/api.dart';
import '../../../core/idioma.dart';
import '../ligas/ligas_repositorio.dart';
import 'estadisticas_repositorio.dart';
import '../../../core/deporte.dart';

/// Estadísticas por jugador contra la API .NET de Friends.
class ApiEstadisticas implements EstadisticasRepositorio {
  ApiEstadisticas(this._api);
  final ApiClient _api;

  static EstadisticasJugador _fila(Map<String, dynamic> f) {
    int n(String k) => (f[k] as num? ?? 0).toInt();
    return EstadisticasJugador(
      usuarioId: f['usuarioId'] as String,
      nombre: (f['nombre'] as String?) ?? 'Jugador',
      partidos: n('partidos'),
      ganados: n('ganados'),
      setsGanados: n('setsGanados'),
      setsPerdidos: n('setsPerdidos'),
      juegosGanados: n('juegosGanados'),
      juegosPerdidos: n('juegosPerdidos'),
      partidosConPuntos: n('partidosConPuntos'),
      puntosGanados: n('puntosGanados'),
      puntosPerdidos: n('puntosPerdidos'),
    );
  }

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw LigasException(e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje);
    }
  }

  @override
  Future<EstadisticasJugador> mias() => _traducir(() async => _fila(await _api.get('/api/estadisticas/mias?deporte=${DeporteControl.instancia.value.codigo}') as Map<String, dynamic>));

  @override
  Future<List<EstadisticasJugador>> grupo(String grupoId) => _traducir(
    () async => ordenarEstadisticas([
      for (final f in (await _api.get('/api/estadisticas/grupo/$grupoId?deporte=${DeporteControl.instancia.value.codigo}') as List).cast<Map<String, dynamic>>()) _fila(f),
    ]),
  );
}
