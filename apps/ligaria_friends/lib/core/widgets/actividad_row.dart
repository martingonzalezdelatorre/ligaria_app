import 'package:flutter/material.dart';
import '../../features/community/domain/modelos.dart';
import '../theme/ligaria_theme.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import '../utils/formato.dart';
import 'jugador_widgets.dart';

/// Fila de actividad reciente: avatar pequeño, frase con el nombre en negrita y la hora.
class ActivityRow extends StatelessWidget {
  const ActivityRow({super.key, required this.actividad, required this.jugador, this.onTap});
  final Actividad actividad;
  final Jugador jugador;
  final VoidCallback? onTap;

  (IconData, String) get _accion => switch (actividad.tipo) {
    TipoActividad.partidoCreado => (Icons.add_circle_outline, 'ha creado un partido'),
    TipoActividad.unidoAGrupo => (Icons.group_add_outlined, 'se ha unido al grupo'),
    TipoActividad.nuevoAmigo => (Icons.person_add_alt_outlined, 'tiene un nuevo amigo:'),
    TipoActividad.partidoOrganizado => (Icons.event_available_outlined, 'ha organizado'),
  };

  @override
  Widget build(BuildContext context) {
    final (icono, accion) = _accion;
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Paleta.blanco,
          borderRadius: BorderRadius.circular(radioEditorial + 2),
          boxShadow: sombraTarjeta,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlayerAvatar(nombre: jugador.nombre, fotoUrl: jugador.fotoUrl, tam: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      style: Tipo.cuerpo.copyWith(fontSize: 14, height: 1.4),
                      children: [
                        TextSpan(text: jugador.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: ' $accion '),
                        TextSpan(text: '«${actividad.detalle}»', style: const TextStyle(fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(Formato.hace(actividad.hace), style: Tipo.secundario.copyWith(fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(icono, size: 18, color: Paleta.grisTexto),
          ],
        ),
      ),
    );
  }
}
