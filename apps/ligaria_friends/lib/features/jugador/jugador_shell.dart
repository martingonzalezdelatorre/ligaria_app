import 'package:flutter/material.dart';
import 'package:ligaria_notificaciones/ligaria_notificaciones.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/deporte.dart';
import '../../core/idioma.dart';
import '../../core/notificaciones.dart';
import '../auth/auth_repositorio.dart';
import '../shell/acceso_legado.dart';
import '../shell/comunidad_shell.dart';
import 'ajustes/ajustes_page.dart';
import 'amistosos/amistosos_repositorio.dart';
import 'estadisticas/estadisticas_page.dart';
import 'grupos/grupos_page.dart';
import 'grupos/grupos_repositorio.dart';
import 'ligas/ligas_repositorio.dart';
import 'ranking/ranking_page.dart';
import 'social/acciones_jugador.dart';
import 'social/chat_page.dart';
import 'store/store_page.dart';

/// Pantalla principal del perfil Jugador. Desde el rediseño editorial monta [ComunidadShell]
/// (Inicio, Descubrir, Partidos, Amigos, Perfil) y deja las funciones anteriores —grupos y
/// ligas, Store, ranking, estadísticas, ajustes y mensajes— accesibles desde el Perfil, con su
/// pantalla y tema originales.
class JugadorShell extends StatelessWidget {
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

  /// Sin servicio (modo demo) no hay bandeja de avisos reales.
  final NotificacionesServicio? notificaciones;

  /// Abre una pantalla anterior con su aspecto original (tema oscuro de `ligaria_ui`).
  static void _cuerpo(BuildContext c, String titulo, Widget cuerpo, {bool deporte = false}) =>
      Navigator.of(c).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            extendBodyBehindAppBar: true,
            appBar: AppBar(title: Text(titulo), bottom: deporte ? const SelectorDeporte() : null),
            body: FondoBlobs(child: SafeArea(child: ContenidoCentrado(child: cuerpo))),
          ),
        ),
      );

  AccesoLegado _legado() => AccesoLegado(
    grupos: (c) => _cuerpo(
      c,
      c.l10n.grupos,
      GruposPage(repo: grupos, ligas: ligas, amistosos: amistosos),
      deporte: true,
    ),
    store: (c) => _cuerpo(c, c.l10n.store, const StorePage()),
    ranking: (c) => _cuerpo(
      c,
      c.l10n.ranking,
      RankingPage(
        grupos: grupos,
        acciones: AccionesJugador(grupos: grupos, ligas: ligas, amistosos: amistosos),
      ),
      deporte: true,
    ),
    estadisticas: (c) => _cuerpo(c, c.l10n.estadisticas, EstadisticasPage(grupos: grupos), deporte: true),
    ajustes: (c) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => AjustesPage(auth: auth))),
    mensajes: (c) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const ConversacionesPage())),
    bandeja: notificaciones == null
        ? null
        : (c) => Navigator.of(c).push(
            MaterialPageRoute<void>(
              builder: (_) => BandejaNotificacionesPage(servicio: notificaciones!, tipos: tiposNotificacion),
            ),
          ),
    salir: onSalir,
    avisosSinLeer: notificaciones?.noLeidas,
  );

  @override
  Widget build(BuildContext context) => ComunidadShell(legado: _legado());
}
