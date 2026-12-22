import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ligaria_notificaciones/ligaria_notificaciones.dart';
import '../../core/auth.dart';
import '../../core/notificaciones.dart';
import '../../core/widgets.dart';
import '../administracion/administracion_home.dart';
import '../alumno/alumno_home.dart';
import '../entrenador/entrenador_home.dart';
import '../consentimiento/aviso_consentimiento.dart';
import 'aviso_suscripcion.dart';
import '../cuenta/cuenta_page.dart';
import '../escuela/escuela_home.dart';
import '../organizador/organizador_home.dart';
import '../superadmin/superadmin_home.dart';
import '../tutorial/tutorial_page.dart';
import 'menu_lateral.dart';
import 'navegador_contenido.dart';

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
        titulo: l10nActual.homeMiLiga,
        icono: Icons.sports_tennis,
        builder: () => const AlumnoHome(),
      ),
    );
  }
  if (perts.any((p) => p.rol == Rol.entrenador)) {
    areas.add(
      AreaApp(
        id: 'entrenador',
        titulo: l10nActual.homeEntrenador,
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
        titulo: l10nActual.homeEscuela,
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
        id: p.coorganizador ? 'coorg-${p.escuelaId}' : 'org-${p.escuelaId}',
        titulo: p.coorganizador
            ? l10nActual.homeCoorganizo
            : (p.esAyuntamiento
                  ? l10nActual.homeAyuntamiento
                  : l10nActual.homeOrganizacion),
        subtitulo: p.escuela,
        icono: p.esAyuntamiento
            ? Icons.account_balance_outlined
            : Icons.emoji_events_outlined,
        builder: () => OrganizadorHome(
          escuelaId: p.escuelaId!,
          escuelaNombre: p.escuela ?? '',
          orgTipo: p.orgTipo,
          coorganizador: p.coorganizador,
        ),
      ),
    );
  }
  // Administración: una por escuela u organización, para quien la administra o la organiza
  // (los co-organizadores, que solo gestionan algunas ligas, no la ven).
  final conAdministracion = <String>{};
  for (final p in perts.where(
    (p) =>
        p.escuelaId != null &&
        (p.rol == Rol.adminEscuela ||
            (p.rol == Rol.organizadorLiga && !p.coorganizador)),
  )) {
    if (!conAdministracion.add(p.escuelaId!)) continue;
    areas.add(
      AreaApp(
        id: 'admin-${p.escuelaId}',
        titulo: l10nActual.menuAdministracion,
        subtitulo: p.escuela,
        icono: Icons.settings_outlined,
        builder: () => AdministracionHome(orgId: p.escuelaId!),
      ),
    );
  }
  if (perts.any((p) => p.rol == Rol.superadmin)) {
    areas.add(
      AreaApp(
        id: 'plataforma',
        titulo: l10nActual.homePlataforma,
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

  /// Un navegador interno por área (solo en pantalla ancha): lo que se abre desde el contenido
  /// se apila dentro y el menú lateral se mantiene siempre a la vista.
  final _navegadores = <String, GlobalKey<NavigatorState>>{};

  /// Tras pulsar «Ya me han invitado» y volver a consultar, sigue sin haber organización.
  /// Vive aquí y no en la pantalla vacía porque ésta se reconstruye mientras se recarga.
  bool _sigueSinInvitacion = false;

  Future<void> _comprobarInvitacion() async {
    setState(() => _sigueSinInvitacion = false);
    ref.invalidate(pertenenciasProvider);
    try {
      final lista = await ref.read(pertenenciasProvider.future);
      if (mounted) setState(() => _sigueSinInvitacion = areasDe(lista).isEmpty);
    } catch (_) {
      // El error de carga ya lo muestra el propio proveedor con su botón de reintento.
    }
  }

  @override
  Widget build(BuildContext context) {
    final perts = ref.watch(pertenenciasProvider);
    return perts.when(
      loading: () =>
          const PantallaCarga(nombre: 'Ligaria IA', paleta: PaletaClara.azul),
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
            body: _SinOrganizacion(
              email: ref.read(authRepositoryProvider).email,
              sigueSinInvitacion: _sigueSinInvitacion,
              onActualizar: _comprobarInvitacion,
              onOtroCorreo: () =>
                  ref.read(authRepositoryProvider).cerrarSesion(),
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
        final cuerpo = FondoBlobs(
          child: Column(
            children: [
              const AvisoSuscripcion(),
              const BannerConsentimiento(),
              Expanded(
                child: KeyedSubtree(
                  key: ValueKey(actual.id),
                  child: Aparece(
                    desplazamiento: 10,
                    child: ContenidoCentrado(child: actual.builder()),
                  ),
                ),
              ),
            ],
          ),
        );

        // Pantalla ancha (tablet / escritorio / web): menú lateral permanente, también con una sola área.
        if (ancha) {
          final tema = Theme.of(context);
          final nav = _navegadores.putIfAbsent(
            actual.id,
            () => GlobalKey<NavigatorState>(),
          );
          // Cuenta y tutorial se abren en la zona de contenido, sin quitar el menú.
          void abrirEnContenido(Widget pagina) {
            final estado = nav.currentState;
            if (estado == null) return;
            estado.popUntil((r) => r.isFirst);
            estado.push(MaterialPageRoute<void>(builder: (_) => pagina));
          }

          return PuertaConsentimiento(
            child: Scaffold(
              body: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MenuLateral(
                    extendido: MediaQuery.sizeOf(context).width >= 1100,
                    seleccionada: areas.indexOf(actual),
                    // Pulsar el área activa vuelve a su pantalla principal; otra área la sustituye.
                    onSeleccion: (i) => areas[i].id == actual.id
                        ? nav.currentState?.popUntil((r) => r.isFirst)
                        : elegir(areas[i]),
                    campana: _campana(),
                    entradas: [
                      for (final a in areas)
                        EntradaMenu(
                          icono: a.icono,
                          titulo: a.titulo,
                          subtitulo: a.subtitulo,
                        ),
                    ],
                    acciones: [
                      AccionMenu(
                        clave: const Key('menu-tutorial'),
                        icono: Icons.help_outline_rounded,
                        etiqueta: context.l10n.tutorial,
                        onTap: () => abrirEnContenido(const TutorialPage()),
                      ),
                      AccionMenu(
                        clave: const Key('menu-cuenta'),
                        icono: Icons.person_rounded,
                        etiqueta: context.l10n.miCuenta,
                        detalle: ref.read(authRepositoryProvider).email,
                        onTap: () => abrirEnContenido(const CuentaPage()),
                      ),
                    ],
                  ),
                  Expanded(
                    child: NavegadorContenido(
                      claveNavegador: nav,
                      idPagina: actual.id,
                      inicio: Column(
                        children: [
                          ContenidoCentrado(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                22,
                                24,
                                12,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  titulo,
                                  style: tema.textTheme.headlineMedium,
                                ),
                              ),
                            ),
                          ),
                          Expanded(child: cuerpo),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return PuertaConsentimiento(
          child: Scaffold(
            appBar: _barra(context, titulo, mostrarLogo: true),
            drawer: areas.length > 1
                ? Drawer(
                    child: SafeArea(
                      child: ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          const Padding(
                            padding: EdgeInsets.fromLTRB(6, 10, 6, 22),
                            child: Row(
                              children: [
                                LogoLigaria(tam: 44),
                                SizedBox(width: 12),
                                Text(
                                  'Ligaria',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final a in areas)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: ItemMenu(
                                icono: a.icono,
                                titulo: a.titulo,
                                subtitulo: a.subtitulo,
                                seleccionado: a.id == actual.id,
                                onTap: () {
                                  elegir(a);
                                  Navigator.of(context).pop();
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                : null,
            body: cuerpo,
          ),
        );
      },
    );
  }

  /// Campana de notificaciones; no aparece sin sesión (demo y tests).
  Widget _campana() {
    final servicio = ref.watch(notificacionesProvider).value;
    if (servicio == null) return const SizedBox.shrink();
    return CampanaNotificaciones(servicio: servicio, tipos: tiposNotificacion);
  }

  AppBar _barra(
    BuildContext context,
    String titulo, {
    bool mostrarLogo = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    return AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleSpacing: mostrarLogo ? 4 : null,
      title: Row(
        children: [
          const LogoLigaria(tam: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              titulo,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w800,
                fontSize: 19,
              ),
            ),
          ),
        ],
      ),
      actions: [
        _campana(),
        IconButton(
          tooltip: context.l10n.tutorial,
          icon: const Icon(Icons.help_outline),
          onPressed: () => context.push('/tutorial'),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: InkWell(
            onTap: () => context.push('/cuenta'),
            customBorder: const CircleBorder(),
            child: Tooltip(
              message: context.l10n.miCuenta,
              child: CircleAvatar(
                radius: 18,
                backgroundColor: cs.primaryContainer,
                child: Icon(Icons.person_rounded, color: cs.primary),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Cuenta sin ninguna organización: explica por qué, con qué correo se ha entrado
/// y permite volver a comprobar la invitación o entrar con otro correo.
class _SinOrganizacion extends StatelessWidget {
  const _SinOrganizacion({
    required this.email,
    required this.sigueSinInvitacion,
    required this.onActualizar,
    required this.onOtroCorreo,
  });
  final String? email;
  final bool sigueSinInvitacion;
  final VoidCallback onActualizar, onOtroCorreo;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: MedallonVacio(icono: Icons.school_outlined)),
              const SizedBox(height: 16),
              Text(
                l.homeSinOrg,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyLarge,
              ),
              if (email != null && email!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l.sinOrgConectado(email!),
                  key: const Key('sin-org-email'),
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleSmall,
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const Key('sin-org-actualizar'),
                onPressed: onActualizar,
                icon: const Icon(Icons.refresh),
                label: Text(l.sinOrgActualizar),
              ),
              if (sigueSinInvitacion) ...[
                const SizedBox(height: 12),
                Text(
                  l.sinOrgSigue,
                  key: const Key('sin-org-sigue'),
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                l.sinOrgAviso,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall,
              ),
              TextButton(
                key: const Key('sin-org-otro-correo'),
                onPressed: onOtroCorreo,
                child: Text(l.sinOrgOtroCorreo),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
