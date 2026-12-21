import 'package:flutter/material.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/formato.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/botones.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/jugador_widgets.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/scope.dart';
import '../../community/presentation/acciones.dart';

/// Avisos de la comunidad (solicitudes, partidos nuevos, plazas libres) y acceso a la bandeja
/// de avisos de Ligaria que ya existía.
class NotificacionesPage extends StatelessWidget {
  const NotificacionesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final legado = context.legado;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SingleChildScrollView(
        child: MarcoPagina(
          max: 760,
          child: Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EditorialTitle('Tus avisos.', enfasis: 'avisos.', sobretitulo: 'Notificaciones', tam: 48),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.avisosSinLeer == 0 ? 'Estás al día.' : '${s.avisosSinLeer} sin leer',
                        style: Tipo.secundario,
                      ),
                    ),
                    if (s.avisosSinLeer > 0) InlineAction(texto: 'Marcar como leídos', onTap: s.marcarAvisosLeidos),
                  ],
                ),
                const Divider(),
                if (s.avisos.isEmpty)
                  const EmptyState(
                    titulo: 'Sin avisos por ahora.',
                    texto: 'Te avisaremos de solicitudes, partidos nuevos y plazas libres.',
                    icono: Icons.notifications_none,
                  )
                else
                  for (final a in s.avisos)
                    InkWell(
                      onTap: a.jugadorId == null ? null : () => Acciones.verPerfil(context, a.jugadorId!),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.linea))),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 6, right: 12),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: a.leido ? Colors.transparent : Paleta.terracota,
                                ),
                              ),
                            ),
                            if (a.jugadorId != null && s.jugador(a.jugadorId!) != null) ...[
                              PlayerAvatar(nombre: s.jugador(a.jugadorId!)!.nombre, tam: 40),
                              const SizedBox(width: 14),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(a.titulo, style: Tipo.nombre.copyWith(fontWeight: a.leido ? FontWeight.w500 : FontWeight.w600)),
                                  const SizedBox(height: 3),
                                  Text(a.detalle, style: Tipo.cuerpo.copyWith(fontSize: 14, color: Paleta.grisTexto)),
                                  const SizedBox(height: 4),
                                  Text(Formato.hace(a.hace), style: Tipo.secundario.copyWith(fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                if (legado.bandeja != null) ...[
                  const SizedBox(height: 32),
                  SecondaryButton(
                    texto: 'Avisos de ligas y grupos',
                    icono: Icons.inbox_outlined,
                    expandido: true,
                    onPressed: () => legado.bandeja!(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
