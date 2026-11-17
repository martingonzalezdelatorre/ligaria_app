import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/auth.dart';
import 'derechos_alumno_ui.dart';
import 'inscripcion_providers.dart';
import 'inscripcion_repositorio.dart';

String etiquetaEstadoInscripcion(String estado) => switch (estado) {
      'PENDIENTE' => 'Pendiente',
      'ACTIVA' => 'Activa',
      'BAJA' => 'Baja',
      _ => estado,
    };

/// Pestaña del tutor: sus inscripciones (para editarlas) y empezar la de un menor nuevo (o continuar su borrador).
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
    final mias = ref.watch(misInscripcionesProvider).value ?? const <InscripcionResumen>[];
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
      if (mias.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Mis inscripciones', style: Theme.of(context).textTheme.titleMedium),
        for (final i in mias)
          ListTile(
            key: Key('editar-${i.id}'),
            leading: const CircleAvatar(child: Icon(Icons.child_care)),
            title: Text(i.nombreCompleto),
            subtitle: Text('Temporada ${i.temporada} · ${etiquetaEstadoInscripcion(i.estado)}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                key: Key('exportar-${i.id}'),
                tooltip: 'Descargar los datos del alumno',
                icon: const Icon(Icons.download_outlined),
                onPressed: () => mostrarExportacion(context, ref, i.jugadorId),
              ),
              const Icon(Icons.edit_outlined),
            ]),
            onTap: i.estado == 'BAJA' ? null : () => context.push('/inscripcion?org=${i.orgId}&inscripcion=${i.id}'),
          ),
      ],
    ]);
  }
}
