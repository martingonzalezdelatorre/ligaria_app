import '../../../core/api.dart';
import '../../../core/idioma.dart';
import '../ligas/ligas_repositorio.dart';
import 'ranking_repositorio.dart';
import '../../../core/deporte.dart';

/// Rankings contra la API .NET de Friends.
class ApiRanking implements RankingRepositorio {
  ApiRanking(this._api);
  final ApiClient _api;

  @override
  String? get miId => _api.usuarioId;

  Future<List<PuestoRanking>> _lista(String ruta) async {
    try {
      return [
        for (final f in (await _api.get('$ruta?deporte=${DeporteControl.instancia.value.codigo}') as List).cast<Map<String, dynamic>>())
          PuestoRanking(
            usuarioId: f['usuarioId'] as String,
            nombre: (f['nombre'] as String?) ?? 'Jugador',
            jugados: (f['jugados'] as num).toInt(),
            ganados: (f['ganados'] as num).toInt(),
          ),
      ];
    } on ApiException catch (e) {
      throw LigasException(e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje);
    }
  }

  @override
  Future<List<PuestoRanking>> ranking() => _lista('/api/ranking/global');

  @override
  Future<List<PuestoRanking>> rankingProvincia() => _lista('/api/ranking/provincia');

  @override
  Future<List<PuestoRanking>> rankingLocalidad() => _lista('/api/ranking/localidad');

  @override
  Future<List<PuestoRanking>> rankingGrupo(String grupoId) => _lista('/api/ranking/grupo/$grupoId');
}
