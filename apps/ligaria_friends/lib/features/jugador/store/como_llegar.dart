import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/idioma.dart';
import '../../compartido/store_modelos.dart';

/// Ruta hasta el punto del mapa o, si el club no lo ha marcado, hasta su dirección.
/// `null` si no hay ninguno de los dos.
Uri? enlaceComoLlegar(Ubicacion? ubicacion, String? direccion) {
  final destino = ubicacion != null
      ? '${ubicacion.latitud},${ubicacion.longitud}'
      : direccion?.trim();
  if (destino == null || destino.isEmpty) return null;
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': destino,
  });
}

Future<void> abrirComoLlegar(BuildContext context, Uri enlace) async {
  final aviso = context.l10n.noSePudoAbrirEnlace;
  final mensajero = ScaffoldMessenger.of(context);
  var ok = false;
  try {
    ok = await launchUrl(enlace, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok) mensajero.showSnackBar(SnackBar(content: Text(aviso)));
}
