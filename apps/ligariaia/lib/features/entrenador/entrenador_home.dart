import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../alumno/alumno_providers.dart';
import '../alumno/liga_tab.dart';
import '../calendario/calendario.dart';
import '../partido/detalle_partido_page.dart';
import 'entrenador_providers.dart';
import 'entrenos_tab.dart';
import 'resultado_form_page.dart';

/// Área entrenador: mis equipos, próxima jornada (con el formulario de resultado), calendario,
/// liga (resultados y clasificación) y entrenos.
class EntrenadorHome extends ConsumerWidget {
  const EntrenadorHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      const _SelectorEquipo(),
      Expanded(child: _secciones(context)),
    ],
  );

  Widget _secciones(BuildContext context) => AreaTabs(
    secciones: [
      SeccionArea(
        Icons.groups_outlined,
        context.l10n.tabMisEquipos,
        const _MisEquiposTab(),
        iconoActivo: Icons.groups,
      ),
      SeccionArea(
        Icons.event_outlined,
        context.l10n.tabProximaJornada,
        const _ProximaJornadaTab(),
        iconoActivo: Icons.event,
      ),
      SeccionArea(
        Icons.calendar_month_outlined,
        context.l10n.secCalendario,
        const CalendarioTab(soloEntrenador: true),
        iconoActivo: Icons.calendar_month,
      ),
      SeccionArea(
        Icons.emoji_events_outlined,
        context.l10n.secLiga,
        const LigaTab(soloEntrenador: true),
        iconoActivo: Icons.emoji_events,
      ),
      SeccionArea(
        Icons.fitness_center_outlined,
        context.l10n.tabEntrenos,
        const EntrenosTab(),
        iconoActivo: Icons.fitness_center,
      ),
    ],
  );
}

/// Un entrenador puede llevar varios equipos: este selector (solo si son más de uno) limita
/// próxima jornada, calendario, liga, clasificación y entrenos a un equipo, o los muestra todos.
class _SelectorEquipo extends ConsumerWidget {
  const _SelectorEquipo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipos = ref.watch(equiposEntrenadorProvider).value ?? const [];
    if (equipos.length < 2) return const SizedBox.shrink();
    final activo = ref.watch(equipoActivoEntrenadorProvider);
    final tema = Theme.of(context);
    Widget chip(String? id, String texto, IconData icono) {
      final elegido = id == activo;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          key: Key('equipo-activo-${id ?? 'todos'}'),
          label: Text(texto),
          selected: elegido,
          showCheckmark: false,
          avatar: Icon(
            icono,
            size: 18,
            color: elegido ? tema.colorScheme.onPrimary : null,
          ),
          selectedColor: tema.colorScheme.primary,
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: elegido ? tema.colorScheme.onPrimary : null,
          ),
          onSelected: (_) =>
              ref.read(equipoActivoEntrenadorProvider.notifier).elegir(id),
        ),
      );
    }

    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          chip(null, context.l10n.filtroTodos, Icons.groups_outlined),
          for (final e in equipos)
            chip(e.equipoId, e.equipo, Icons.shield_outlined),
        ],
      ),
    );
  }
}

class _MisEquiposTab extends ConsumerWidget {
  const _MisEquiposTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipos = ref.watch(equiposEntrenadorProvider);
    return AsyncView<List<EquipoEntrenado>>(
      value: equipos,
      onRetry: () => ref.invalidate(equiposEntrenadorProvider),
      builder: (lista) => lista.isEmpty
          ? EstadoVacio(
              icono: Icons.groups_outlined,
              texto: context.l10n.sinEntrenar,
            )
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(equiposEntrenadorProvider),
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [for (final e in lista) _TarjetaEquipo(equipo: e)],
              ),
            ),
    );
  }
}

class _TarjetaEquipo extends ConsumerWidget {
  const _TarjetaEquipo({required this.equipo});
  final EquipoEntrenado equipo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final jugadores = ref.watch(jugadoresDeEquipoProvider(equipo.equipoId));
    final varios =
        (ref.watch(equiposEntrenadorProvider).value ?? const []).length > 1;
    final activo = ref.watch(equipoActivoEntrenadorProvider) == equipo.equipoId;
    return Card(
      shape: activo
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: tema.colorScheme.primary, width: 2),
            )
          : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // con varios equipos, tocar uno lo elige (otra vez, vuelve a «Todos»)
        onTap: varios
            ? () => ref
                  .read(equipoActivoEntrenadorProvider.notifier)
                  .elegir(activo ? null : equipo.equipoId)
            : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(equipo.equipo, style: tema.textTheme.titleMedium),
              Text(equipo.escuela, style: tema.textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(
                equipo.ligas.isEmpty
                    ? context.l10n.sinLiga
                    : equipo.ligas.map((l) => l.nombre).join(' · '),
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(context.l10n.plantilla, style: tema.textTheme.labelLarge),
              const SizedBox(height: 4),
              jugadores.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => Text(context.l10n.errPlantilla),
                data: (js) => js.isEmpty
                    ? Text(context.l10n.sinJugadoresTodavia)
                    : Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final j in js)
                            Chip(label: Text(j.nombreCompleto)),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProximaJornadaTab extends ConsumerWidget {
  const _ProximaJornadaTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(proximaJornadaProvider);
    return AsyncView<List<EncuentroVista>>(
      value: datos,
      onRetry: () => ref.invalidate(proximaJornadaProvider),
      builder: (todos) {
        // Con un equipo elegido, solo sus encuentros.
        final mios = {
          for (final e in equiposDeArea(ref, true).value ?? const <MiEquipo>[])
            e.equipoId,
        };
        final lista = todos
            .where(
              (e) => mios.contains(e.localId) || mios.contains(e.visitanteId),
            )
            .toList();
        if (lista.isEmpty) {
          return EstadoVacio(
            icono: Icons.event_outlined,
            texto: context.l10n.sinEncuentros,
          );
        }
        final siguiente = siguienteEncuentro(lista);
        Widget tarjeta(EncuentroVista e) => TarjetaEncuentro(
          encuentro: e,
          destacados: mios,
          trailing: e.confirmado
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('abrir-convocatoria-${e.id}'),
                      tooltip: context.l10n.convocatoria,
                      icon: const Icon(Icons.how_to_reg_outlined, size: 20),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DetallePartidoPage(
                            encuentro: e,
                            destacados: mios,
                          ),
                        ),
                      ),
                    ),
                    const Icon(Icons.edit_note, size: 20),
                  ],
                ),
          onTap: () => _abrir(context, ref, e, mios),
        );
        Widget etiqueta(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(t, style: Theme.of(context).textTheme.labelLarge),
        );
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(proximaJornadaProvider),
          child: ListView(
            children: [
              if (siguiente != null) ...[
                etiqueta(context.l10n.siguienteEncuentro),
                tarjeta(siguiente),
              ],
              etiqueta(context.l10n.tabCalendario),
              for (final e in lista.where((e) => e != siguiente)) tarjeta(e),
            ],
          ),
        );
      },
    );
  }

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref,
    EncuentroVista e,
    Set<String> mios,
  ) async {
    if (e.confirmado) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DetallePartidoPage(encuentro: e, destacados: mios),
        ),
      );
      return;
    }
    final enviado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ResultadoFormPage(encuentro: e)),
    );
    if (enviado == true) {
      ref.invalidate(proximaJornadaProvider);
      if (context.mounted) avisar(context, context.l10n.resultadoGuardado);
    }
  }
}
