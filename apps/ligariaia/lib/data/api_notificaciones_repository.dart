import 'dart:async';

import 'package:ligaria_notificaciones/ligaria_notificaciones.dart';

import '../core/api.dart';

/// Notificaciones sobre la API .NET. Sin tiempo real: [nuevas] consulta la bandeja cada
/// [intervalo] y emite las que aún no conocía (las que llegan con la app cerrada las recupera
/// `NotificacionesServicio.refrescar`).
class ApiNotificacionesRepository implements NotificacionesRepositorio {
  ApiNotificacionesRepository(
    this._api, {
    required this.usuarioId,
    this.intervalo = const Duration(seconds: 30),
  });

  final ApiClient _api;
  final Duration intervalo;

  @override
  final String usuarioId;

  static Notificacion _aNotificacion(Map<String, dynamic> f) =>
      Notificacion.desdeMapa({
        'id': f['id'],
        'tipo': f['tipo'],
        'titulo': f['titulo'],
        'cuerpo': f['cuerpo'],
        'datos': f['datos'],
        'created_at': f['createdAt'],
        'leida_at': f['leidaAt'],
      });

  @override
  Stream<Notificacion> nuevas() {
    late final StreamController<Notificacion> ctrl;
    Timer? timer;
    final conocidas = <String>{};
    var primera = true;
    Future<void> sondear() async {
      try {
        final lista = await listar();
        for (final n in lista.reversed) {
          if (conocidas.add(n.id) && !primera && !n.leida) ctrl.add(n);
        }
        primera = false;
      } catch (_) {
        // Sin conexión o sesión caducada: se reintenta en el siguiente ciclo.
      }
    }

    ctrl = StreamController<Notificacion>(
      onListen: () {
        unawaited(sondear());
        timer = Timer.periodic(intervalo, (_) => unawaited(sondear()));
      },
      onCancel: () => timer?.cancel(),
    );
    return ctrl.stream;
  }

  @override
  Future<List<Notificacion>> listar({int limite = 50}) async {
    final filas =
        (await _api.get('/api/notificaciones', query: {'limite': '$limite'})
                as List)
            .cast<Map<String, dynamic>>();
    return filas.map(_aNotificacion).toList();
  }

  @override
  Future<void> marcarLeida(String id) =>
      _api.put('/api/notificaciones/$id/leida');

  @override
  Future<void> marcarTodasLeidas() => _api.put('/api/notificaciones/leidas');

  @override
  Future<Map<String, PreferenciaNotificacion>> preferencias() async {
    final filas = (await _api.get('/api/notificaciones/preferencias') as List)
        .cast<Map<String, dynamic>>();
    return {
      for (final f in filas)
        f['tipo'] as String: PreferenciaNotificacion(
          app: f['app'] as bool,
          email: f['email'] as bool,
        ),
    };
  }

  @override
  Future<void> guardarPreferencia(String tipo, PreferenciaNotificacion pref) =>
      _api.put(
        '/api/notificaciones/preferencias/${Uri.encodeComponent(tipo)}',
        {'app': pref.app, 'email': pref.email},
      );
}
