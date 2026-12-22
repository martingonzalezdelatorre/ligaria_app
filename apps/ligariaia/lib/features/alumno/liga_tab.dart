import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/cuadro.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../partido/detalle_partido_page.dart';
import 'alumno_providers.dart';

/// Lista desplazable con pull-to-refresh (también cuando está vacía).
class _Refrescable extends StatelessWidget {
  const _Refrescable({required this.onRefresh, required this.children});
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: children,
    ),
  );
}

Widget _vacio(IconData i, String t) => SizedBox(
  height: 320,
  child: EstadoVacio(icono: i, texto: t),
);

/// Pestaña «Liga»: el selector de ligas solo filtra la vista.
class LigaTab extends ConsumerStatefulWidget {
  const LigaTab({super.key, this.soloEntrenador = false});

  /// En el área del entrenador: solo las ligas de los equipos que entrena.
  final bool soloEntrenador;
  @override
  ConsumerState<LigaTab> createState() => _LigaTabState();
}

class _LigaTabState extends ConsumerState<LigaTab> {
  String? _ligaId;

  @override
  Widget build(BuildContext context) {
    var ligas = ref.watch(misLigasProvider);
    final solo = widget.soloEntrenador;
    if (solo) {
      final equipos = equiposDeArea(ref, true);
      final ids = {for (final e in equipos.value ?? const []) e.ligaId};
      ligas = equipos.isLoading
          ? const AsyncValue.loading()
          : ligas.whenData((l) => l.where((x) => ids.contains(x.id)).toList());
    } else {
      final familia = {
        for (final e in equiposDeArea(ref, false).value ?? const []) e.ligaId,
      };
      final entreno = {
        for (final e in equiposDeArea(ref, true).value ?? const []) e.ligaId,
      };
      ligas = ligas.whenData(
        (l) => l
            .where((x) => familia.contains(x.id) || !entreno.contains(x.id))
            .toList(),
      );
    }
    return AsyncView<List<Liga>>(
      value: ligas,
      onRetry: () {
        ref.invalidate(misLigasProvider);
        ref.invalidate(misEquiposProvider);
      },
      builder: (lista) {
        if (lista.isEmpty) {
          return EstadoVacio(
            icono: Icons.emoji_events_outlined,
            texto: context.l10n.sinParticipacion,
          );
        }
        final actual = lista.firstWhere(
          (l) => l.id == _ligaId,
          orElse: () => lista.first,
        );
        return Column(
          children: [
            if (lista.length > 1)
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  children: [
                    for (final l in lista)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(l.nombre),
                          selected: l.id == actual.id,
                          showCheckmark: false,
                          avatar: Icon(
                            l.deporte == 'Pádel'
                                ? Icons.sports_tennis
                                : Icons.sports_tennis_outlined,
                            size: 18,
                            color: l.id == actual.id
                                ? Theme.of(context).colorScheme.onPrimary
                                : null,
                          ),
                          selectedColor: Theme.of(context).colorScheme.primary,
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: l.id == actual.id
                                ? Theme.of(context).colorScheme.onPrimary
                                : null,
                          ),
                          onSelected: (_) => setState(() => _ligaId = l.id),
                        ),
                      ),
                  ],
                ),
              ),
            Aparece(
              child: ResumenLiga(
                key: ValueKey('r${actual.id}'),
                liga: actual,
                mostrarNombre: lista.length == 1,
                soloEntrenador: solo,
              ),
            ),
            Expanded(
              child: LigaDetalle(
                key: ValueKey(actual.id),
                liga: actual,
                soloEntrenador: solo,
              ),
            ),
          ],
        );
      },
    );
  }
}

class LigaDetalle extends ConsumerWidget {
  const LigaDetalle({
    super.key,
    required this.liga,
    this.soloEntrenador = false,
  });
  final Liga liga;
  final bool soloEntrenador;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Un cuadro de eliminatoria no tiene tabla de puntos: se llama «Cuadro» y no hay clasificación.
    final eliminatoria = liga.esEliminatoria;
    return DefaultTabController(
      length: eliminatoria ? 3 : 4,
      child: Column(
        children: [
          PestanasPildora(
            desplazable: true,
            tabs: [
              Tab(text: context.l10n.tabMiEquipo),
              Tab(
                text: eliminatoria
                    ? context.l10n.tabCuadro
                    : context.l10n.tabCalendario,
              ),
              Tab(text: context.l10n.resultados),
              if (!eliminatoria) Tab(text: context.l10n.clasificacion),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _MiEquipo(liga: liga, solo: soloEntrenador),
                _Calendario(liga: liga, solo: soloEntrenador),
                _Resultados(liga: liga, solo: soloEntrenador),
                if (!eliminatoria)
                  _Clasificacion(liga: liga, solo: soloEntrenador),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ids de mis equipos en la liga (para resaltar).
Set<String> _misEquiposIds(WidgetRef ref, Liga liga, bool solo) =>
    (equiposDeArea(ref, solo).value ?? const <MiEquipo>[])
        .where((e) => e.ligaId == liga.id)
        .map((e) => e.equipoId)
        .toSet();

/// Abre el detalle de un partido (equipos y jugadores, fecha y hora, lugar).
void _abrirDetalle(BuildContext context, EncuentroVista e, Set<String> mios) =>
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetallePartidoPage(encuentro: e, destacados: mios),
      ),
    );

class _MiEquipo extends ConsumerWidget {
  const _MiEquipo({required this.liga, required this.solo});
  final Liga liga;
  final bool solo;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nombres = solo
        ? const <String, List<String>>{}
        : ref.watch(nombresPorEquipoProvider).value ??
              const <String, List<String>>{};
    return AsyncView<List<MiEquipo>>(
      value: equiposDeArea(ref, solo),
      onRetry: () => ref.invalidate(misEquiposProvider),
      builder: (todos) {
        final mios = todos.where((e) => e.ligaId == liga.id).toList();
        return _Refrescable(
          onRefresh: () async {
            ref.invalidate(misEquiposProvider);
            await ref.read(misEquiposProvider.future);
          },
          children: [
            if (mios.isEmpty)
              _vacio(Icons.groups_outlined, context.l10n.sinEquipoLiga),
            for (final e in mios)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  leading: AvatarEquipo(e.equipo, tam: 46),
                  title: Text(
                    e.equipo,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: Text(
                    [
                      ?nombres[e.equipoId]?.join(', '),
                      e.escuela,
                      etiquetaRolEquipo(e.rol),
                    ].join(' · '),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

String etiquetaRolEquipo(String rol) => switch (rol) {
  'entrenador' => l10nActual.rolEntrenador,
  'alumno' => l10nActual.rolJugador,
  'tutor' => l10nActual.rolFamilia,
  _ => rol,
};

/// Calendario del alumno. Con eliminatoria se alterna entre el cuadro dibujado y la lista: en una eliminatoria
/// pura el cuadro es la vista inicial; en grupos + playoff, la lista.
class _Calendario extends ConsumerStatefulWidget {
  const _Calendario({required this.liga, required this.solo});
  final Liga liga;
  final bool solo;
  @override
  ConsumerState<_Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends ConsumerState<_Calendario> {
  bool? _cuadro; // null = vista inicial según el formato

  Liga get liga => widget.liga;

  @override
  Widget build(BuildContext context) {
    final mios = _misEquiposIds(ref, liga, widget.solo);
    final descansos =
        ref.watch(descansosProvider(liga.id)).value ?? const <Descanso>[];
    // Pases directos de la primera ronda (eliminatoria o playoff); un fallo al cargarlos no oculta el cuadro.
    final byes = liga.formato == 'LIGA'
        ? const <Descanso>[]
        : ref
              .watch(pasanDirectoProvider(liga.id))
              .maybeWhen(data: (l) => l, orElse: () => const <Descanso>[]);
    return AsyncView<List<EncuentroVista>>(
      value: ref.watch(encuentrosProvider(liga.id)),
      onRetry: () => ref.invalidate(encuentrosProvider(liga.id)),
      builder: (encs) {
        final jornadas = agruparEncuentros(encs);
        final hayCuadro = encs.any((e) => e.esEliminatoria);
        final cuadro = hayCuadro && (_cuadro ?? liga.esEliminatoria);
        return _Refrescable(
          onRefresh: () async {
            ref.invalidate(encuentrosProvider(liga.id));
            ref.invalidate(descansosProvider(liga.id));
            ref.invalidate(pasanDirectoProvider(liga.id));
            await ref.read(encuentrosProvider(liga.id).future);
          },
          children: [
            if (jornadas.isEmpty)
              _vacio(
                Icons.event_outlined,
                liga.esEliminatoria
                    ? context.l10n.cuadroNoPublicado
                    : context.l10n.calendarioNoPublicado,
              ),
            if (hayCuadro)
              SelectorVistaCuadro(
                cuadro: cuadro,
                etiquetaCuadro: liga.esMixto
                    ? context.l10n.playoff
                    : context.l10n.llaves,
                onCambio: (v) => setState(() => _cuadro = v),
              ),
            if (cuadro)
              CuadrosEliminatoria(
                encuentros: encs,
                byes: byes,
                destacados: mios,
              )
            else
              for (final j in jornadas) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    j.titulo,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final e in j.encuentros)
                  TarjetaEncuentro(
                    encuentro: e,
                    destacados: mios,
                    onTap: () => _abrirDetalle(context, e, mios),
                  ),
                if (j.esEliminatoria && j.jornada == 1)
                  for (final b in byes.where(
                    (b) => b.jornada == 1 && (b.categoria ?? '') == j.categoria,
                  ))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      child: Text(
                        context.l10n.pasaDirecto(b.equipo),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: mios.contains(b.equipoId)
                              ? FontWeight.bold
                              : null,
                        ),
                      ),
                    ),
                // los descansos son de la fase de liga y solo del grupo de esa jornada
                if (!j.esEliminatoria)
                  for (final d in descansos.where(
                    (d) =>
                        d.jornada == j.jornada &&
                        j.equiposDelGrupo.contains(d.equipoId),
                  ))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      child: Text(
                        context.l10n.descansa(d.equipo),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: mios.contains(d.equipoId)
                              ? FontWeight.bold
                              : null,
                        ),
                      ),
                    ),
              ],
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _Resultados extends ConsumerWidget {
  const _Resultados({required this.liga, required this.solo});
  final Liga liga;
  final bool solo;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mios = _misEquiposIds(ref, liga, solo);
    return AsyncView<List<EncuentroVista>>(
      value: ref.watch(encuentrosProvider(liga.id)),
      onRetry: () => ref.invalidate(encuentrosProvider(liga.id)),
      builder: (encs) {
        final jugados =
            encs.where((e) => e.confirmado && e.tieneMarcador).toList()
              ..sort((a, b) => b.jornada.compareTo(a.jornada));
        return _Refrescable(
          onRefresh: () async {
            ref.invalidate(encuentrosProvider(liga.id));
            await ref.read(encuentrosProvider(liga.id).future);
          },
          children: [
            if (jugados.isEmpty)
              _vacio(
                Icons.scoreboard_outlined,
                context.l10n.sinResultadosConfirmados,
              ),
            for (final e in jugados)
              TarjetaEncuentro(
                encuentro: e,
                destacados: mios,
                onTap: () => _abrirDetalle(context, e, mios),
              ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _Clasificacion extends ConsumerWidget {
  const _Clasificacion({required this.liga, required this.solo});
  final Liga liga;
  final bool solo;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mios = _misEquiposIds(ref, liga, solo);
    return AsyncView<List<FilaClasificacion>>(
      value: ref.watch(clasificacionProvider(liga.id)),
      onRetry: () => ref.invalidate(clasificacionProvider(liga.id)),
      builder: (filas) => _Refrescable(
        onRefresh: () async {
          ref.invalidate(clasificacionProvider(liga.id));
          await ref.read(clasificacionProvider(liga.id).future);
        },
        children: [
          if (filas.isEmpty)
            _vacio(Icons.leaderboard_outlined, context.l10n.clasifPendiente)
          else
            ClasificacionPorCategoria(filas: filas, destacados: mios),
        ],
      ),
    );
  }
}

/// Tarjeta principal de la liga: estado, mi equipo, posición, puntos y próximo partido.
class ResumenLiga extends ConsumerWidget {
  const ResumenLiga({
    super.key,
    required this.liga,
    this.mostrarNombre = true,
    this.soloEntrenador = false,
  });
  final Liga liga;
  final bool mostrarNombre, soloEntrenador;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mios = _misEquiposIds(ref, liga, soloEntrenador);
    // Todos mis equipos en la liga (p. ej. dos hijos), sin repetir.
    final misDeLiga = {
      for (final e
          in equiposDeArea(ref, soloEntrenador).value ?? const <MiEquipo>[])
        if (e.ligaId == liga.id) e.equipoId: e,
    }.values.toList();
    final miEquipo = misDeLiga.firstOrNull;
    final nombres = soloEntrenador
        ? const <String, List<String>>{}
        : ref.watch(nombresPorEquipoProvider).value ??
              const <String, List<String>>{};
    final filas = liga.esEliminatoria
        ? const <FilaClasificacion>[] // un cuadro no tiene clasificación
        : ref.watch(clasificacionProvider(liga.id)).value ??
              const <FilaClasificacion>[];
    final fila = filas.where((f) => mios.contains(f.equipoId)).firstOrNull;
    final encs =
        ref.watch(encuentrosProvider(liga.id)).value ??
        const <EncuentroVista>[];
    final proximo = siguienteEncuentro(
      encs.where(
        (e) => mios.contains(e.localId) || mios.contains(e.visitanteId),
      ),
    );
    final rival = proximo == null
        ? null
        : (mios.contains(proximo.localId) ? proximo.visitante : proximo.local);
    final tema = Theme.of(context);
    // En una eliminatoria no hay puesto ni puntos: se muestra la ronda y la situación de mi equipo.
    final byes = liga.esEliminatoria
        ? ref
              .watch(pasanDirectoProvider(liga.id))
              .maybeWhen(data: (l) => l, orElse: () => const <Descanso>[])
        : const <Descanso>[];
    final situacion = liga.esEliminatoria
        ? situacionEliminatoria(
            encs,
            mios,
            pasoDirecto: byes.any((b) => mios.contains(b.equipoId)),
          )
        : null;

    // Texto sobre la tarjeta destacada: blanco en azul, tinta en salvia y en oscuro.
    final sobre = tema.brightness == Brightness.light
        ? PaletaClara.de(context).sobreAcento
        : tinta;
    Widget dato(String valor, String etiqueta, {IconData? icono}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: sobre.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              etiqueta,
              style: tema.textTheme.labelSmall?.copyWith(
                color: sobre.withValues(alpha: .7),
                letterSpacing: .4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              valor,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.titleLarge?.copyWith(
                color: sobre,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          // En claro, de salvia clara a salvia pálida; en oscuro, el degradado lima original.
          colors: [
            acentoDe(context),
            tema.brightness == Brightness.light
                ? PaletaClara.de(context).acentoSuave
                : const Color(0xFF5FE08A),
          ],
        ),
        boxShadow: [
          if (!esPlana(context))
            BoxShadow(
              color: acentoDe(context).withValues(alpha: .28),
              blurRadius: 36,
            ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: PistaPainter(opacidad: .16, grosor: 1.6),
            ),
          ),
          const Positioned(right: 14, top: 10, child: BolaTenis(tam: 42)),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Insignia(
                      etiquetaEstadoLiga(liga.estado),
                      color: sobre,
                      icono: Icons.bolt,
                    ),
                    if (liga.deporte != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        nombreDeporte(liga.deporte),
                        style: tema.textTheme.labelLarge?.copyWith(
                          color: sobre.withValues(alpha: .75),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                if (mostrarNombre)
                  Text(
                    liga.nombre,
                    style: tema.textTheme.headlineSmall?.copyWith(
                      color: sobre,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                if (misDeLiga.length > 1)
                  // Varios equipos (p. ej. dos hijos): una fila por equipo, para verlos todos.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 190),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (final e in misDeLiga)
                            _FilaEquipo(
                              equipo: e,
                              hijos: nombres[e.equipoId]?.join(', '),
                              liga: liga,
                              filas: filas,
                              encuentros: encs,
                              byes: byes,
                            ),
                        ],
                      ),
                    ),
                  )
                else if (miEquipo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        AvatarEquipo(miEquipo.equipo, tam: 26, destacado: true),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            miEquipo.equipo,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.titleMedium?.copyWith(
                              color: sobre,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (misDeLiga.length <= 1) const SizedBox(height: 14),
                if (misDeLiga.length <= 1)
                  Row(
                    children: [
                      if (situacion != null) ...[
                        dato(situacion.ronda, context.l10n.rondaMay),
                        const SizedBox(width: 8),
                        dato(
                          etiquetaSituacionEliminatoria(situacion.estado),
                          context.l10n.situacionMay,
                        ),
                      ] else ...[
                        dato(
                          fila == null ? '—' : '${fila.posicion}º',
                          context.l10n.puestoMay,
                        ),
                        const SizedBox(width: 8),
                        dato(
                          fila == null ? '—' : '${fila.puntos}',
                          context.l10n.puntosMay,
                        ),
                      ],
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: tema.brightness == Brightness.light
                                ? PaletaClara.de(context).primarioFuerte
                                : tinta,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.proximoPartidoMay,
                                style: tema.textTheme.labelSmall?.copyWith(
                                  color: Colors.white70,
                                  letterSpacing: .4,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                rival == null
                                    ? context.l10n.sinFecha
                                    : context.l10n.vsRival(rival),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tema.textTheme.titleSmall?.copyWith(
                                  color: tema.brightness == Brightness.light
                                      ? Colors.white
                                      : acentoDe(context),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (proximo != null)
                                Text(
                                  fechaCorta(proximo.fecha),
                                  style: tema.textTheme.bodySmall?.copyWith(
                                    color: Colors.white70,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Resumen compacto de uno de mis equipos: de quién es, puesto y puntos (o ronda) y próximo rival.
class _FilaEquipo extends StatelessWidget {
  const _FilaEquipo({
    required this.equipo,
    required this.liga,
    required this.filas,
    required this.encuentros,
    required this.byes,
    this.hijos,
  });
  final MiEquipo equipo;
  final String? hijos;
  final Liga liga;
  final List<FilaClasificacion> filas;
  final List<EncuentroVista> encuentros;
  final List<Descanso> byes;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final id = equipo.equipoId;
    final String estado;
    if (liga.esEliminatoria) {
      final s = situacionEliminatoria(encuentros, {
        id,
      }, pasoDirecto: byes.any((b) => b.equipoId == id));
      estado = '${s.ronda} · ${etiquetaSituacionEliminatoria(s.estado)}';
    } else {
      final f = filas.where((f) => f.equipoId == id).firstOrNull;
      estado = f == null
          ? '—'
          : '${l.puestoMay} ${f.posicion}º · ${l.puntosMay} ${f.puntos}';
    }
    final proximo = siguienteEncuentro(
      encuentros.where((e) => e.localId == id || e.visitanteId == id),
    );
    final siguiente = proximo == null
        ? l.sinFecha
        : [
            l.vsRival(
              proximo.localId == id ? proximo.visitante : proximo.local,
            ),
            if (proximo.fecha != null) fechaCorta(proximo.fecha),
          ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tema.brightness == Brightness.light
            ? PaletaClara.de(context).primarioFuerte
            : tinta,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          AvatarEquipo(equipo.equipo, tam: 30, destacado: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [?hijos, equipo.equipo].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleSmall?.copyWith(
                    color: tema.brightness == Brightness.light
                        ? Colors.white
                        : acentoDe(context),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                for (final t in [estado, siguiente])
                  Text(
                    t,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
