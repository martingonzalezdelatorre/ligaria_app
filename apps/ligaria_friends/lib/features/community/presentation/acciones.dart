import 'package:flutter/material.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/widgets/aviso.dart';
import '../../matches/presentation/match_detail_page.dart';
import '../../players/presentation/player_profile_page.dart';
import '../application/scope.dart';
import '../domain/modelos.dart';

/// Acciones compartidas entre pantallas (navegación a detalle + confirmaciones). Evitan repetir
/// la misma lógica en cada widget.
abstract final class Acciones {
  static Future<void> verPerfil(BuildContext c, String jugadorId) =>
      Rutas.abrir<void>(c, PlayerProfilePage(jugadorId: jugadorId));

  static Future<void> verPartido(BuildContext c, String partidoId) =>
      Rutas.abrir<void>(c, MatchDetailPage(partidoId: partidoId));

  static void anadirAmigo(BuildContext c, Jugador j) {
    c.comunidadAccion.enviarSolicitud(j.id);
    mostrarAviso(
      c,
      'Solicitud enviada a ${j.nombrePila}.',
      accion: 'Deshacer',
      onAccion: () => c.comunidadAccion.cancelarSolicitud(j.id),
    );
  }

  static void cancelarSolicitud(BuildContext c, Jugador j) {
    c.comunidadAccion.cancelarSolicitud(j.id);
    mostrarAviso(c, 'Solicitud a ${j.nombrePila} cancelada.');
  }

  static void aceptar(BuildContext c, Jugador j) {
    c.comunidadAccion.aceptarSolicitud(j.id);
    mostrarAviso(c, 'Ahora ${j.nombrePila} forma parte de tu comunidad.');
  }

  static void rechazar(BuildContext c, Jugador j) {
    c.comunidadAccion.rechazarSolicitud(j.id);
    mostrarAviso(c, 'Solicitud de ${j.nombrePila} rechazada.');
  }
}
