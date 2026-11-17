import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/auth.dart';

/// Pestaña del tutor: empezar (o continuar el borrador de) la inscripción de un menor en su escuela.
class InscripcionTab extends ConsumerWidget {
  const InscripcionTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final escuelas = (ref.watch(pertenenciasProvider).value ?? const <Pertenencia>[])
        .where((p) => p.rol == Rol.tutor && p.escuelaId != null && p.orgTipo == 'ESCUELA')
        .toList();
    if (escuelas.isEmpty) {
      return const EstadoVacio(icono: Icons.assignment_outlined, texto: 'No tienes ninguna escuela desde la que inscribir.');
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final e in escuelas)
        Card(
          child: ListTile(
            key: Key('inscribir-${e.escuelaId}'),
            leading: const Icon(Icons.assignment_ind_outlined),
            title: Text('Inscribir a un menor en ${e.escuela ?? 'la escuela'}'),
            subtitle: const Text('Si dejaste una inscripción a medias, se recuperará su borrador.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/inscripcion?org=${e.escuelaId}'),
          ),
        ),
    ]);
  }
}
