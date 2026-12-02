import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../../core/idioma.dart';
import 'confirmacion_repositorio.dart';

enum _Accion { autorizar, retirar }

/// Diálogo para autorizar (o retirar la autorización de) el borrado de un partido con resultado.
/// Un partido registrado solo se borra cuando lo autorizan todos sus jugadores, de los dos equipos.
/// Devuelve true si algo cambió en el servidor (para que la pantalla se recargue).
Future<bool> dialogoBorradoPartido(
  BuildContext context, {
  required Confirmacion c,
  String? amistosoId,
  String? partidoId,
}) async {
  final l = context.l10n;
  final accion = await showDialog<_Accion>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.borrarPartido),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.borradoExplica),
          const SizedBox(height: 12),
          Text(
            l.borradoAutorizadoN(c.borradoAutorizado, c.total),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancelar)),
        if (c.yoAutoriceBorrado)
          TextButton(
            onPressed: () => Navigator.pop(ctx, _Accion.retirar),
            child: Text(l.retirarAutorizacion),
          )
        else
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _Accion.autorizar),
            child: Text(l.autorizarBorrado),
          ),
      ],
    ),
  );
  if (accion == null || !context.mounted) return false;
  final repo = ConfirmacionRepositorio.instancia;
  try {
    if (accion == _Accion.retirar) {
      await repo.retirarAutorizacionBorrado(
        amistosoId: amistosoId,
        partidoId: partidoId,
      );
    } else {
      final borrado = await repo.autorizarBorrado(
        amistosoId: amistosoId,
        partidoId: partidoId,
      );
      if (context.mounted) {
        avisar(context, borrado ? l.partidoBorrado : l.borradoRegistrado);
      }
    }
    return true;
  } catch (_) {
    if (context.mounted) avisar(context, l.errBorrado);
    return false;
  }
}
