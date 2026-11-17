import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'inscripcion_providers.dart';
import 'inscripcion_repositorio.dart';

/// Exportación de los datos de un alumno (acceso/portabilidad). Los datos solo viven en memoria mientras el
/// diálogo está abierto: no se guardan en localStorage ni en ningún otro almacenamiento del navegador.
Future<void> mostrarExportacion(BuildContext context, WidgetRef ref, String jugadorId) async {
  final repo = ref.read(inscripcionRepositorioProvider);
  final messenger = ScaffoldMessenger.of(context);
  final String texto;
  try {
    texto = const JsonEncoder.withIndent('  ').convert(await repo.exportarAlumno(jugadorId));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('No se pudieron exportar los datos.')));
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Datos del alumno (JSON)'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(child: SelectableText(texto, key: const Key('exportacion-json'), style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
      ),
      actions: [
        TextButton(
          key: const Key('exportacion-copiar'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: texto));
            if (ctx.mounted) Navigator.pop(ctx);
            messenger.showSnackBar(const SnackBar(content: Text('Datos copiados. Guárdalos en un lugar seguro.')));
          },
          child: const Text('Copiar'),
        ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
      ],
    ),
  );
}

/// Supresión (solo administración). El servidor decide si se elimina o se anonimiza por plazo legal de conservación.
Future<void> confirmarSupresion(BuildContext context, WidgetRef ref, InscripcionResumen i) async {
  final repo = ref.read(inscripcionRepositorioProvider);
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Suprimir datos del alumno'),
      content: Text('Se suprimirán los datos de ${i.nombreCompleto}: ficha, tutores, personas autorizadas, salud y datos de pago. '
          'Si la ley obliga a conservar datos de facturación, se anonimizará el resto y se conservará solo lo imprescindible. '
          'Esta acción no se puede deshacer.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(key: const Key('supresion-confirmar'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Suprimir')),
      ],
    ),
  );
  if (ok != true) return;
  try {
    final modo = await repo.suprimirAlumno(i.jugadorId);
    ref.invalidate(misInscripcionesProvider);
    messenger.showSnackBar(SnackBar(
        content: Text(modo == 'ANONIMIZADO'
            ? 'Datos anonimizados: se conserva lo mínimo exigido por el plazo legal.'
            : 'Datos eliminados por completo.')));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('No se pudo suprimir los datos.')));
  }
}
