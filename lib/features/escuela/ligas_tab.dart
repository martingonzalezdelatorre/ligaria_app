import 'package:flutter/material.dart';
import '../../core/formulario.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets.dart';
import '../../data/liga_repository.dart';
import '../../data/models.dart';
import 'escuela_providers.dart';

/// Ligas abiertas a inscripción: inscribir uno de mis equipos del mismo deporte.
class LigasTab extends ConsumerWidget {
  const LigasTab({super.key, required this.escuelaId});
  final String escuelaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(ligasAbiertasProvider);
    return AsyncView<List<LigaAbierta>>(
      value: datos,
      onRetry: () => ref.invalidate(ligasAbiertasProvider),
      builder: (lista) => lista.isEmpty
          ? const EstadoVacio(
              icono: Icons.emoji_events_outlined,
              texto: 'No hay ligas abiertas a inscripción ahora mismo.',
            )
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(ligasAbiertasProvider),
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  for (final l in lista)
                    Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.emoji_events_outlined),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l.nombre,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${l.deporte} · organiza ${l.organizadora}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.tonal(
                                key: Key('inscribir-${l.id}'),
                                onPressed: () => _inscribir(context, ref, l),
                                child: const Text('Inscribir un equipo'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Future<void> _inscribir(
    BuildContext context,
    WidgetRef ref,
    LigaAbierta liga,
  ) async {
    final repo = ref.read(ligaRepositoryProvider);
    try {
      final equipos = await ref.read(equiposEscuelaProvider(escuelaId).future);
      final validos = equipos
          .where((e) => e.deporteId == liga.deporteId)
          .toList();
      if (!context.mounted) return;
      final id = await elegirDeLista<String>(
        context,
        icono: Icons.emoji_events_outlined,
        titulo: 'Inscribir equipo',
        subtitulo: liga.nombre,
        opciones: [for (final e in validos) (e.id, e.nombre, null)],
        vacio: 'No tienes equipos de ${liga.deporte}. Crea uno en «Equipos».',
      );
      if (id == null) return;
      await repo.inscribirEquipo(liga.id, id);
      if (context.mounted)
        avisar(context, 'Equipo inscrito en ${liga.nombre}.');
    } catch (e) {
      if (context.mounted) avisar(context, mensajeErrorEscuela(e));
    }
  }
}
