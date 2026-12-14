import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth.dart';
import '../../core/ilustraciones.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../alumno/alumno_home.dart';
import '../entrenador/entrenador_home.dart';
import '../escuela/escuela_home.dart';
import '../organizador/organizador_home.dart';
import '../superadmin/superadmin_home.dart';

/// Un «área» de trabajo según los roles del usuario.
class AreaApp {
  const AreaApp({
    required this.id,
    required this.titulo,
    this.subtitulo,
    required this.icono,
    required this.builder,
  });
  final String id, titulo;
  final String? subtitulo;
  final IconData icono;
  final Widget Function() builder;
}

/// Deriva las áreas de las pertenencias. Una persona con varios roles ve varias áreas.
List<AreaApp> areasDe(List<Pertenencia> perts) {
  final areas = <AreaApp>[];
  if (perts.any((p) => p.rol == Rol.alumno || p.rol == Rol.tutor)) {
    areas.add(
      AreaApp(
        id: 'familia',
        titulo: 'Mi liga',
        icono: Icons.sports_tennis,
        builder: () => const AlumnoHome(),
      ),
    );
  }
  if (perts.any((p) => p.rol == Rol.entrenador)) {
    areas.add(
      AreaApp(
        id: 'entrenador',
        titulo: 'Entrenador',
        icono: Icons.groups_outlined,
        builder: () => const EntrenadorHome(),
      ),
    );
  }
  for (final p in perts.where(
    (p) => p.rol == Rol.adminEscuela && p.escuelaId != null,
  )) {
    areas.add(
      AreaApp(
        id: 'escuela-${p.escuelaId}',
        titulo: 'Escuela',
        subtitulo: p.escuela,
        icono: Icons.school_outlined,
        builder: () => EscuelaHome(
          escuelaId: p.escuelaId!,
          escuelaNombre: p.escuela ?? '',
          orgTipo: p.orgTipo,
        ),
      ),
    );
  }
  for (final p in perts.where(
    (p) => p.rol == Rol.organizadorLiga && p.escuelaId != null,
  )) {
    areas.add(
      AreaApp(
        id: 'org-${p.escuelaId}',
        titulo: p.esAyuntamiento ? 'Ayuntamiento' : 'Organización',
        subtitulo: p.escuela,
        icono: p.esAyuntamiento
            ? Icons.account_balance_outlined
            : Icons.emoji_events_outlined,
        builder: () => OrganizadorHome(
          escuelaId: p.escuelaId!,
          escuelaNombre: p.escuela ?? '',
          orgTipo: p.orgTipo,
        ),
      ),
    );
  }
  if (perts.any((p) => p.rol == Rol.superadmin)) {
    areas.add(
      AreaApp(
        id: 'plataforma',
        titulo: 'Plataforma',
        icono: Icons.admin_panel_settings_outlined,
        builder: () => const SuperadminHome(),
      ),
    );
  }
  return areas;
}

/// Pantalla de inicio: muestra el área activa; con varias áreas, un menú lateral para cambiar.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});
  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String? _areaId;

  @override
  Widget build(BuildContext context) {
    final perts = ref.watch(pertenenciasProvider);
    return perts.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: _barra(context, 'Ligaria'),
        body: AsyncView<void>(
          value: AsyncValue.error(e, StackTrace.empty),
          builder: (_) => const SizedBox(),
          onRetry: () => ref.invalidate(pertenenciasProvider),
        ),
      ),
      data: (lista) {
        final areas = areasDe(lista);
        if (areas.isEmpty) {
          return Scaffold(
            appBar: _barra(context, 'Ligaria'),
            body: const EstadoVacio(
              icono: Icons.school_outlined,
              texto:
                  'Tu cuenta aún no está asociada a ninguna organización.\nPide a tu administrador que te invite.',
            ),
          );
        }
        final actual = areas.firstWhere(
          (a) => a.id == _areaId,
          orElse: () => areas.first,
        );
        final ancha = Pantalla.esAncha(context);
        final titulo = actual.subtitulo == null
            ? actual.titulo
            : '${actual.titulo} · ${actual.subtitulo}';
        void elegir(AreaApp a) => setState(() => _areaId = a.id);
        final cuerpo = FondoApp(
          child: KeyedSubtree(
            key: ValueKey(actual.id),
            child: ContenidoCentrado(child: actual.builder()),
          ),
        );

        // Pantalla ancha (tablet / escritorio / web): barra lateral blanca permanente.
        if (ancha && areas.length > 1) {
          final tema = Theme.of(context);
          final cs = tema.colorScheme;
          return Scaffold(
            body: Row(
              children: [
                Container(
                  width: 248,
                  decoration: BoxDecoration(
                    border: Border(
                      right: BorderSide(color: Marca.de(context).borde),
                    ),
                  ),
                  child: Material(
                    color: Marca.de(context).superficie,
                    child: SafeArea(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                            child: Row(
                              children: [
                                const LogoLigaria(tam: 36),
                                const SizedBox(width: 10),
                                Text(
                                  'Ligaria',
                                  style: tema.textTheme.titleLarge,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              children: [
                                for (final a in areas)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    child: Material(
                                      color: a.id == actual.id
                                          ? cs.primaryContainer
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => elegir(a),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 11,
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                a.icono,
                                                size: 22,
                                                color: a.id == actual.id
                                                    ? cs.primary
                                                    : cs.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      a.titulo,
                                                      style: tema
                                                          .textTheme
                                                          .titleSmall
                                                          ?.copyWith(
                                                            color:
                                                                a.id ==
                                                                    actual.id
                                                                ? cs.onPrimaryContainer
                                                                : cs.onSurface,
                                                          ),
                                                    ),
                                                    if (a.subtitulo != null)
                                                      Text(
                                                        a.subtitulo!,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: tema
                                                            .textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                              color: cs
                                                                  .onSurfaceVariant,
                                                            ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Divider(),
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.help_outline),
                            title: const Text('Tutorial'),
                            onTap: () => context.push('/tutorial'),
                          ),
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.account_circle_outlined),
                            title: const Text('Mi cuenta'),
                            onTap: () => context.push('/cuenta'),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 24, 28, 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            titulo,
                            style: tema.textTheme.headlineSmall,
                          ),
                        ),
                      ),
                      Expanded(child: cuerpo),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Móvil: barra simple; el título cambia de área (hoja inferior) si hay varias.
        final varias = areas.length > 1;
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 60,
            titleSpacing: 16,
            title: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: varias
                  ? () => _elegirArea(context, areas, actual, elegir)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            actual.titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (actual.subtitulo != null)
                            Text(
                              actual.subtitulo!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                        ],
                      ),
                    ),
                    if (varias) const Icon(Icons.keyboard_arrow_down_rounded),
                  ],
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  onTap: () => context.push('/cuenta'),
                  customBorder: const CircleBorder(),
                  child: Tooltip(
                    message: 'Mi cuenta',
                    child: CircleAvatar(
                      radius: 19,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: cuerpo,
        );
      },
    );
  }

  void _elegirArea(
    BuildContext context,
    List<AreaApp> areas,
    AreaApp actual,
    void Function(AreaApp) elegir,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final a in areas)
              ListTile(
                minVerticalPadding: 12,
                leading: Icon(
                  a.icono,
                  color: a.id == actual.id
                      ? Theme.of(ctx).colorScheme.primary
                      : null,
                ),
                title: Text(
                  a.titulo,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: a.subtitulo == null ? null : Text(a.subtitulo!),
                trailing: a.id == actual.id
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(ctx).colorScheme.primary,
                      )
                    : null,
                onTap: () {
                  elegir(a);
                  Navigator.of(ctx).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  AppBar _barra(
    BuildContext context,
    String titulo, {
    bool mostrarLogo = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    return AppBar(
      titleSpacing: mostrarLogo ? 4 : null,
      title: Row(
        children: [
          const LogoLigaria(tam: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              titulo,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Tutorial',
          icon: const Icon(Icons.help_outline),
          onPressed: () => context.push('/tutorial'),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: InkWell(
            onTap: () => context.push('/cuenta'),
            customBorder: const CircleBorder(),
            child: Tooltip(
              message: 'Mi cuenta',
              child: CircleAvatar(
                radius: 17,
                backgroundColor: cs.primaryContainer,
                child: Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: cs.primary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Logotipo de marca: cuadrado redondeado con degradado y raqueta.
class LogoLigaria extends StatelessWidget {
  const LogoLigaria({super.key, this.tam = 48});
  final double tam;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        color: verdeMarca,
        borderRadius: BorderRadius.circular(tam * .28),
      ),
      child: Icon(Icons.sports_tennis, color: Colors.white, size: tam * .55),
    );
  }
}
