import 'package:flutter/material.dart';
import 'package:ligaria_notificaciones/ligaria_notificaciones.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/notificaciones.dart';
import '../auth/auth_repositorio.dart';
import 'ajustes/ajustes_page.dart';
import 'amistosos/amistosos_repositorio.dart';
import 'grupos/grupos_page.dart';
import 'grupos/grupos_repositorio.dart';
import 'ligas/ligas_repositorio.dart';
import 'ranking/ranking_page.dart';
import 'social/acciones_jugador.dart';
import 'social/chat_page.dart';
import 'store/store_page.dart';
import '../../core/idioma.dart';
import '../../core/deporte.dart';

/// Pantalla principal del perfil Jugador: grupos, ligas y partidos, y Store.
class JugadorShell extends StatefulWidget {
  const JugadorShell({
    super.key,
    required this.grupos,
    required this.ligas,
    required this.amistosos,
    this.onSalir,
    this.auth,
    this.notificaciones,
  });
  final GruposRepositorio grupos;
  final LigasRepositorio ligas;
  final AmistososRepositorio amistosos;
  final VoidCallback? onSalir;

  /// Para cambiar la contraseña desde Ajustes.
  final AuthRepositorio? auth;

  /// Sin servicio (modo demo) no se muestra la campana.
  final NotificacionesServicio? notificaciones;

  @override
  State<JugadorShell> createState() => _JugadorShellState();
}

class _JugadorShellState extends State<JugadorShell> {
  int _seccion = 0;

  List<({IconData icono, IconData activo, String texto})> _destinos(
    AppL10n l,
  ) => [
    (icono: Icons.groups_outlined, activo: Icons.groups, texto: l.grupos),
    (
      icono: Icons.storefront_outlined,
      activo: Icons.storefront,
      texto: l.store,
    ),
    (
      icono: Icons.emoji_events_outlined,
      activo: Icons.emoji_events,
      texto: l.ranking,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ancha = MediaQuery.sizeOf(context).width >= 720;
    final destinos = _destinos(context.l10n);
    final contenido = IndexedStack(
      index: _seccion,
      children: [
        GruposPage(
          repo: widget.grupos,
          ligas: widget.ligas,
          amistosos: widget.amistosos,
        ),
        const StorePage(),
        RankingPage(
          grupos: widget.grupos,
          acciones: AccionesJugador(
            grupos: widget.grupos,
            ligas: widget.ligas,
            amistosos: widget.amistosos,
          ),
        ),
      ],
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        bottom: const SelectorDeporte(),
        title: const Row(
          children: [
            LogoLigaria(tam: 34, icono: Icons.groups),
            SizedBox(width: 12),
            Text('Ligaria Friends'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.l10n.mensajesTitulo,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ConversacionesPage()),
            ),
            icon: const Icon(Icons.forum_outlined),
          ),
          if (widget.notificaciones != null)
            CampanaNotificaciones(
              servicio: widget.notificaciones!,
              tipos: tiposNotificacion,
            ),
          IconButton(
            tooltip: context.l10n.ajustesCuenta,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AjustesPage(auth: widget.auth),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          if (widget.onSalir != null)
            IconButton(
              tooltip: context.l10n.cerrarSesion,
              onPressed: widget.onSalir,
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      bottomNavigationBar: ancha
          ? null
          : NavigationBar(
              selectedIndex: _seccion,
              onDestinationSelected: (i) => setState(() => _seccion = i),
              destinations: [
                for (final d in destinos)
                  NavigationDestination(
                    icon: Icon(d.icono),
                    selectedIcon: Icon(d.activo),
                    label: d.texto,
                  ),
              ],
            ),
      body: FondoBlobs(
        child: SafeArea(
          child: Row(
            children: [
              if (ancha)
                NavigationRail(
                  backgroundColor: Colors.transparent,
                  selectedIndex: _seccion,
                  onDestinationSelected: (i) => setState(() => _seccion = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in destinos)
                      NavigationRailDestination(
                        icon: Icon(d.icono),
                        selectedIcon: Icon(d.activo),
                        label: Text(d.texto),
                      ),
                  ],
                ),
              Expanded(child: ContenidoCentrado(child: contenido)),
            ],
          ),
        ),
      ),
    );
  }
}
