import 'package:flutter/material.dart';
import '../../../core/widgets/jugador_widgets.dart';
import '../application/scope.dart';
import '../domain/modelos.dart';
import 'acciones.dart';

/// [PlayerRow] conectado al store: muestra la acción de amistad que corresponde y abre el perfil.
class JugadorFila extends StatelessWidget {
  const JugadorFila({
    super.key,
    required this.jugador,
    this.subtitulo,
    this.compacta = false,
    this.mostrarDisponibilidad = false,
  });
  final Jugador jugador;
  final String? subtitulo;
  final bool compacta, mostrarDisponibilidad;

  @override
  Widget build(BuildContext context) {
    final store = context.comunidad;
    final j = jugador;
    return PlayerRow(
      jugador: j,
      subtitulo: subtitulo,
      compacta: compacta,
      mostrarDisponibilidad: mostrarDisponibilidad,
      onTap: () => Acciones.verPerfil(context, j.id),
      trailing: FriendAction(
        estado: store.estado(j.id),
        onAnadir: () => Acciones.anadirAmigo(context, j),
        onCancelar: () => Acciones.cancelarSolicitud(context, j),
        onAceptar: () => Acciones.aceptar(context, j),
        onRechazar: () => Acciones.rechazar(context, j),
      ),
    );
  }
}
