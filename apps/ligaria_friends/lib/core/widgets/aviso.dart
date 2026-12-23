import 'package:flutter/material.dart';
import '../utils/responsive.dart';

/// Confirmación discreta de una acción (snackbar plano del sistema editorial).
void mostrarAviso(BuildContext context, String texto, {String? accion, VoidCallback? onAccion}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto),
        duration: const Duration(seconds: 3),
        // En pantallas anchas manda el ancho fijo del tema.
        margin: Bp.esTablet(context) ? null : const EdgeInsets.fromLTRB(20, 0, 20, 20),
        action: accion != null && onAccion != null
            ? SnackBarAction(label: accion, onPressed: onAccion)
            : null,
      ),
    );
}
