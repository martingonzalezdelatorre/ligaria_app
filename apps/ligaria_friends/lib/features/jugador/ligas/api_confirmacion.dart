import '../../../core/api.dart';
import 'confirmacion_repositorio.dart';

/// Confirmación de resultados y borrado autorizado contra la API .NET de Friends.
class ApiConfirmacion implements ConfirmacionRepositorio {
  ApiConfirmacion(this._api);
  final ApiClient _api;

  @override
  Future<Map<String, Confirmacion>> delGrupo(String? grupoId) async {
    final filas = (await _api.get('/api/confirmaciones', query: {'grupoId': grupoId}) as List).cast<Map<String, dynamic>>();
    return {
      for (final f in filas)
        f['refId'] as String: Confirmacion(
          total: (f['total'] as num).toInt(),
          confirmados: (f['confirmados'] as num).toInt(),
          yoJuego: f['yoJuego'] as bool,
          yoConfirmado: f['yoConfirmado'] as bool,
          confirmadoServidor: f['confirmado'] as bool?,
          confirmaHasta: f['confirmaHasta'] == null ? null : DateTime.parse(f['confirmaHasta'] as String).toLocal(),
          borradoAutorizado: (f['borradoAutorizado'] as num).toInt(),
          yoAutoriceBorrado: f['yoAutoriceBorrado'] as bool,
        ),
    };
  }

  Map<String, dynamic> _ref(String? amistosoId, String? partidoId) => {'amistosoId': amistosoId, 'partidoId': partidoId};

  @override
  Future<void> confirmar({String? amistosoId, String? partidoId}) async {
    await _api.post('/api/confirmaciones', _ref(amistosoId, partidoId));
  }

  @override
  Future<bool> autorizarBorrado({String? amistosoId, String? partidoId}) async {
    final r = await _api.post('/api/borrados/autorizar', _ref(amistosoId, partidoId)) as Map<String, dynamic>;
    return r['borrado'] == true;
  }

  @override
  Future<void> retirarAutorizacionBorrado({String? amistosoId, String? partidoId}) async {
    await _api.post('/api/borrados/retirar', _ref(amistosoId, partidoId));
  }
}
