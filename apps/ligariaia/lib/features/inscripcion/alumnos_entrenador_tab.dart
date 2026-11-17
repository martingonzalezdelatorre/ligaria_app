import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/widgets.dart';
import 'inscripcion_providers.dart';
import 'inscripcion_repositorio.dart';

/// Entrenador: alumnos de sus grupos. Del alumno solo ve nivel, grupo, alergias y contacto de emergencia;
/// el servidor no entrega nada más (no es un filtro de la interfaz).
class AlumnosEntrenadorTab extends ConsumerWidget {
  const AlumnosEntrenadorTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView<List<AlumnoEntrenador>>(
        value: ref.watch(alumnosEntrenadorProvider),
        onRetry: () => ref.invalidate(alumnosEntrenadorProvider),
        builder: (lista) => lista.isEmpty
            ? const EstadoVacio(icono: Icons.child_care, texto: 'Aún no tienes alumnos asignados a tus grupos.')
            : ListView(padding: const EdgeInsets.all(8), children: [
                for (final a in lista)
                  ListTile(
                    key: Key('alumno-${a.inscripcionId}'),
                    leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                    title: Text(a.nombreCompleto),
                    subtitle: Text([if (a.grupo != null) a.grupo!, if (a.nivel != null) a.nivel!.toLowerCase()].join(' · ')),
                    trailing: const Icon(Icons.medical_information_outlined),
                    onTap: () => showDialog<void>(context: context, builder: (_) => _FichaDialogo(inscripcionId: a.inscripcionId)),
                  ),
              ]),
      );
}

class _FichaDialogo extends ConsumerWidget {
  const _FichaDialogo({required this.inscripcionId});
  final String inscripcionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AlertDialog(
        title: const Text('Ficha del alumno'),
        content: FutureBuilder<FichaEntrenador>(
          future: ref.read(inscripcionRepositorioProvider).fichaEntrenador(inscripcionId),
          builder: (context, snap) {
            if (snap.hasError) return const Text('No se pudo cargar la ficha.');
            final f = snap.data;
            if (f == null) return const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()));
            Widget fila(String k, String? v) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text.rich(TextSpan(children: [TextSpan(text: '$k: ', style: const TextStyle(fontWeight: FontWeight.w600)), TextSpan(text: v ?? '—')])),
                );
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${f.nombre} ${f.apellidos}'.trim(), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              fila('Nivel', f.nivel?.toLowerCase()),
              fila('Grupo', f.grupo),
              fila('Alergias', f.alergias),
              fila('Contacto de emergencia', f.contactoNombre),
              fila('Teléfono', f.contactoTelefono),
              fila('Parentesco', f.contactoParentesco),
            ]);
          },
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar'))],
      );
}
