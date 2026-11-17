import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/widgets.dart';
import '../escuela/escuela_providers.dart';
import 'derechos_alumno_ui.dart';
import 'inscripcion_providers.dart';
import 'inscripcion_repositorio.dart';
import 'inscripcion_tab.dart' show etiquetaEstadoInscripcion;

/// Administración de la escuela: ve todas las inscripciones, cambia su estado, asigna grupo y abre la ficha completa.
class InscripcionesAdminTab extends ConsumerWidget {
  const InscripcionesAdminTab({super.key, required this.escuelaId});
  final String escuelaId;

  Future<void> _cambiar(BuildContext context, WidgetRef ref, String id, {String? estado, bool grupo = false, String? grupoId}) async {
    try {
      await ref.read(inscripcionRepositorioProvider).actualizarAdministracion(id, estado: estado, cambiarGrupo: grupo, grupoEquipoId: grupoId);
      ref.invalidate(misInscripcionesProvider);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo actualizar la inscripción.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipos = ref.watch(equiposEscuelaProvider(escuelaId)).value ?? const [];
    return AsyncView<List<InscripcionResumen>>(
      value: ref.watch(misInscripcionesProvider),
      onRetry: () => ref.invalidate(misInscripcionesProvider),
      builder: (todas) {
        final lista = todas.where((i) => i.orgId == escuelaId).toList();
        if (lista.isEmpty) {
          return const EstadoVacio(icono: Icons.assignment_outlined, texto: 'Todavía no hay inscripciones.');
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(misInscripcionesProvider),
          child: ListView(padding: const EdgeInsets.all(8), children: [
            for (final i in lista)
              Card(
                key: Key('insc-${i.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text('${i.numeroAlumno == null ? '' : '#${i.numeroAlumno} · '}${i.nombreCompleto}',
                            style: Theme.of(context).textTheme.titleSmall),
                      ),
                      TextButton.icon(
                        key: Key('abrir-${i.id}'),
                        onPressed: () => context.push('/inscripcion?org=${i.orgId}&inscripcion=${i.id}'),
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: const Text('Abrir'),
                      ),
                      PopupMenuButton<String>(
                        key: Key('mas-${i.id}'),
                        tooltip: 'Derechos del interesado',
                        onSelected: (v) => v == 'exportar' ? mostrarExportacion(context, ref, i.jugadorId) : confirmarSupresion(context, ref, i),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'exportar', child: Text('Exportar datos')),
                          PopupMenuItem(value: 'suprimir', child: Text('Suprimir datos')),
                        ],
                      ),
                    ]),
                    Text('Temporada ${i.temporada}${i.nivel == null ? '' : ' · ${i.nivel!.toLowerCase()}'}', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 8),
                    Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      DropdownButton<String>(
                        key: Key('estado-${i.id}'),
                        value: i.estado,
                        items: [
                          for (final e in const ['PENDIENTE', 'ACTIVA', 'BAJA']) DropdownMenuItem(value: e, child: Text(etiquetaEstadoInscripcion(e))),
                        ],
                        onChanged: (v) => v == null || v == i.estado ? null : _cambiar(context, ref, i.id, estado: v),
                      ),
                      DropdownButton<String?>(
                        key: Key('grupo-${i.id}'),
                        value: equipos.any((e) => e.id == i.grupoId) ? i.grupoId : null,
                        hint: const Text('Sin grupo'),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Sin grupo')),
                          for (final e in equipos) DropdownMenuItem<String?>(value: e.id, child: Text(e.nombre)),
                        ],
                        onChanged: (v) => _cambiar(context, ref, i.id, grupo: true, grupoId: v),
                      ),
                    ]),
                  ]),
                ),
              ),
          ]),
        );
      },
    );
  }
}
