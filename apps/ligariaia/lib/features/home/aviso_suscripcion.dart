import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/idioma.dart';
import '../../data/suscripcion_repository.dart';

/// Franja bajo la barra con el estado de la suscripción de la organización:
/// · caducada → solo lectura, para todos (los responsables ven cómo renovar);
/// · prueba o suscripción a punto de terminar → solo para los responsables.
class AvisoSuscripcion extends ConsumerWidget {
  const AvisoSuscripcion({super.key});

  /// Avisar a los responsables cuando queden este número de días o menos.
  static const diasAviso = 14;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(misSuscripcionesProvider).value ?? const [];
    final aviso = _elegir(lista);
    if (aviso == null) return const SizedBox.shrink();
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final urgente = aviso.caducada || (aviso.diasRestantes ?? 99) <= 3;
    final texto = aviso.caducada
        ? (aviso.gestiona
              ? l.suscCaducadaGestor(aviso.organizacion)
              : l.suscCaducadaMiembro(aviso.organizacion))
        : aviso.plan == 'PRUEBA'
        ? l.suscPrueba(aviso.organizacion, aviso.diasRestantes ?? 0)
        : l.suscVence(aviso.organizacion, aviso.diasRestantes ?? 0);
    return Material(
      key: const Key('aviso-suscripcion'),
      color: urgente ? cs.errorContainer : cs.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              aviso.caducada ? Icons.lock_outline : Icons.schedule,
              color: urgente ? cs.onErrorContainer : cs.onTertiaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                texto,
                style: TextStyle(
                  color: urgente ? cs.onErrorContainer : cs.onTertiaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// El aviso más importante: primero una caducada; si no, lo más próximo a terminar entre las que gestiona.
  static SuscripcionOrg? _elegir(List<SuscripcionOrg> lista) {
    final caducadas = lista.where((s) => s.caducada).toList();
    if (caducadas.isNotEmpty) {
      return caducadas.firstWhere((s) => s.gestiona, orElse: () => caducadas.first);
    }
    final proximas =
        lista
            .where(
              (s) =>
                  s.gestiona &&
                  (s.estado == 'PRUEBA' || s.estado == 'ACTIVA') &&
                  s.diasRestantes != null &&
                  s.diasRestantes! <= diasAviso,
            )
            .toList()
          ..sort((a, b) => a.diasRestantes!.compareTo(b.diasRestantes!));
    return proximas.isEmpty ? null : proximas.first;
  }
}
