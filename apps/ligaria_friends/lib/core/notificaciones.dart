import 'package:ligaria_notificaciones/ligaria_notificaciones.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'api_notificaciones.dart';
import 'config.dart';
import 'idioma.dart';

/// Tipos que emite el backend (`public.notificacion.tipo`) y su etiqueta en las preferencias.
Map<String, String> get tiposNotificacion {
  final l = l10nActual;
  return {
    'resultado_por_confirmar': l.notifResultadosPorConfirmar,
    'borrado_partido': l.notifBorradoPartido,
    'pedido_nuevo': l.notifPedidoNuevo,
    'pedido_cancelado': l.notifPedidoCancelado,
    'pedido_estado': l.notifPedidoEstado,
    'reserva_nueva': l.notifReservaNueva,
    'reserva_cancelada': l.notifReservaCancelada,
    'mensaje': l.accMensaje,
  };
}

/// Servicio de notificaciones de la sesión actual; `null` en modo demo.
Future<NotificacionesServicio?> crearServicioNotificaciones(ApiClient api) async {
  if (AppConfig.demo) return null;
  return NotificacionesServicio(
    repo: ApiNotificaciones(api),
    avisos: AvisosLocales(),
    prefs: await SharedPreferences.getInstance(),
  );
}
