import 'dart:async';

import '../../../core/api.dart';
import 'marcador_repositorio.dart';
import 'tanteo.dart';

/// Marcador en directo contra la API .NET: sin realtime, los seguidores consultan cada pocos segundos.
class ApiMarcador implements MarcadorRepositorio {
  ApiMarcador(this._api, {this.intervaloVer = const Duration(seconds: 3), this.intervaloDirecto = const Duration(seconds: 8)});
  final ApiClient _api;
  final Duration intervaloVer, intervaloDirecto;

  @override
  Future<void> publicar({String? amistosoId, String? partidoId, Tanteo? tanteo}) async {
    await _api.put('/api/marcador', {'amistosoId': amistosoId, 'partidoId': partidoId, 'estado': tanteo?.toJson()});
  }

  /// Consulta ahora y después cada [cada], hasta que se cancela la suscripción. Un fallo puntual no corta el flujo.
  Stream<T> _sondear<T>(Future<T> Function() leer, Duration cada) async* {
    while (true) {
      try {
        yield await leer();
      } on ApiException {
        // Se reintenta en el siguiente ciclo.
      }
      await Future<void>.delayed(cada);
    }
  }

  @override
  Stream<Tanteo?> ver({String? amistosoId, String? partidoId}) => _sondear<Tanteo?>(() async {
    final r = await _api.get('/api/marcador', query: {'amistosoId': amistosoId, 'partidoId': partidoId});
    return r is Map<String, dynamic> ? Tanteo.fromJson(r) : null;
  }, intervaloVer).distinct((a, b) => a?.toJson().toString() == b?.toJson().toString());

  @override
  Stream<Set<String>> enDirecto(String? grupoId) => _sondear<Set<String>>(
    () async => ((await _api.get('/api/marcador/en-directo', query: {'grupoId': grupoId})) as List).cast<String>().toSet(),
    intervaloDirecto,
  ).distinct((a, b) => a.length == b.length && a.containsAll(b));
}
