import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/textos_legales_repository.dart';
import '../administracion/textos_legales_page.dart' show etiquetaProceso;

/// Textos legales de la escuela que la madre, padre o tutor aún no ha aceptado para un jugador.
/// Cuando la escuela edita un texto ya firmado, su versión nueva aparece aquí automáticamente.
class TextosPendientes extends ConsumerWidget {
  const TextosPendientes({super.key, required this.jugadorId});
  final String jugadorId;

  Future<void> _aceptar(
    BuildContext context,
    WidgetRef ref,
    TextoPendiente t,
  ) async {
    final mensajero = ScaffoldMessenger.of(context);
    final l = context.l10n;
    try {
      await ref
          .read(textosLegalesRepositoryProvider)
          .aceptar(t.jugadorId, t.textoId, t.version);
    } catch (_) {
      mensajero.showSnackBar(SnackBar(content: Text(l.errTextoLegal)));
    }
    ref.invalidate(textosPendientesProvider(jugadorId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendientes = ref.watch(textosPendientesProvider(jugadorId)).value;
    if (pendientes == null || pendientes.isEmpty) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    final tema = Theme.of(context);
    return Card(
      key: const Key('textos-pendientes'),
      margin: const EdgeInsets.only(top: 8),
      color: tema.colorScheme.errorContainer.withValues(alpha: .4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.gavel_outlined, color: tema.colorScheme.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.textosPendientesTitulo,
                    style: tema.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            for (final t in pendientes)
              ExpansionTile(
                key: Key('pendiente-${t.textoId}'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(t.titulo),
                subtitle: Text(
                  [
                    etiquetaProceso(context, t.proceso),
                    if (t.esNuevaVersion) l.textoNuevaVersionEtiqueta,
                  ].join(' · '),
                ),
                children: [
                  Text(t.contenido, style: tema.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      key: Key('aceptar-${t.textoId}'),
                      onPressed: () => _aceptar(context, ref, t),
                      child: Text(l.aceptoTexto),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
