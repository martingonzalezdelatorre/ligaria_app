import 'package:flutter/material.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/ancho.dart';
import '../application/scope.dart';
import '../domain/modelos.dart';
import 'acciones.dart';

/// Fila compacta de jugador, conectada al store: abre el perfil y ofrece la
/// acción que toca según la relación.
class JugadorAncho extends StatelessWidget {
  const JugadorAncho({super.key, required this.jugador, this.detalle, this.onEscribir});
  final Jugador jugador;

  /// Sustituye a «Getafe, a 1,2 km».
  final String? detalle;

  /// Con los amigos, cambia «Ver» por «Escribir».
  final VoidCallback? onEscribir;

  @override
  Widget build(BuildContext context) {
    final j = jugador;
    void ver() => Acciones.verPerfil(context, j.id);
    final (texto, tono, accion) = switch (context.comunidad.estado(j.id)) {
      EstadoAmistad.ninguna => ('Añadir', TonoBoton.verde, () => Acciones.anadirAmigo(context, j)),
      EstadoAmistad.enviada => ('Enviada', TonoBoton.contorno, () => Acciones.cancelarSolicitud(context, j)),
      EstadoAmistad.recibida => ('Aceptar', TonoBoton.verde, () => Acciones.aceptar(context, j)),
      EstadoAmistad.amigo => (onEscribir == null ? 'Ver' : 'Escribir', TonoBoton.contorno, onEscribir ?? ver),
    };
    final gris = Ancho.texto(14, color: Ancho.gris);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: ver,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  AvatarAncho(j, disponible: j.disponibleHoy),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          j.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Ancho.texto(15, peso: FontWeight.w600, alto: 1.3),
                        ),
                        Text(
                          '${Formato.deporte(j.deporte)}, nivel ${Formato.nivel(j.nivel)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: gris,
                        ),
                        Text(
                          detalle ?? '${j.localidad}, ${Formato.distancia(j.distanciaKm)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: gris,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          label: '$texto, ${j.nombre}',
          child: BotonAncho(texto, tono: tono, compacto: true, onPressed: accion),
        ),
      ],
    );
  }
}
