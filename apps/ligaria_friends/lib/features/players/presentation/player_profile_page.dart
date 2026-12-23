import 'package:flutter/material.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/botones.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/hoja_filtros.dart';
import '../../../core/widgets/jugador_widgets.dart';
import '../../../core/widgets/partido_widgets.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import '../../matches/presentation/create_match_page.dart';
import 'perfil_secciones.dart';

/// Perfil de otro jugador: personalidad primero, datos después.
class PlayerProfilePage extends StatelessWidget {
  const PlayerProfilePage({super.key, required this.jugadorId});
  final String jugadorId;

  /// Cuadro para escribir a un jugador (también se abre desde Amigos).
  static Future<void> escribir(BuildContext context, Jugador j) {
    final texto = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    return mostrarHojaFiltros<void>(
      context,
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mensaje para ${j.nombrePila}', style: Tipo.titulo(28)),
                const SizedBox(height: 16),
                TextField(
                  controller: texto,
                  autofocus: true,
                  maxLines: 4,
                  decoration: InputDecoration(hintText: '¿Echamos un partido esta semana?'),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: PrimaryButton(
                    texto: 'Enviar',
                    icono: Icons.send_outlined,
                    onPressed: () {
                      if (texto.text.trim().isEmpty) return;
                      Navigator.of(sheet).pop();
                      messenger.showSnackBar(SnackBar(content: Text('Mensaje enviado a ${j.nombrePila}.')));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(texto.dispose);
  }

  Future<void> _invitar(BuildContext context, Jugador j) {
    final store = context.comunidadAccion;
    final propios = [
      for (final p in store.partidos)
        if (p.organizadorId == store.yo.id && !p.cancelado && p.libres > 0 && !p.inscritos.contains(j.id)) p,
    ];
    final messenger = ScaffoldMessenger.of(context);
    return mostrarHojaFiltros<void>(
      context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Invitar a ${j.nombrePila}', style: Tipo.titulo(28)),
              const SizedBox(height: 8),
              if (propios.isEmpty)
                Text('No tienes partidos abiertos que organices tú. Crea uno y vuelve a invitar.', style: Tipo.cuerpo.copyWith(color: Paleta.grisTexto))
              else ...[
                Text('Elige uno de tus partidos:', style: Tipo.secundario),
                for (final p in propios)
                  MatchRow(
                    partido: p,
                    compacta: true,
                    onTap: () {
                      Navigator.of(sheet).pop();
                      messenger.showSnackBar(SnackBar(content: Text('Invitación enviada a ${j.nombrePila}.')));
                    },
                  ),
              ],
              const SizedBox(height: 16),
              SecondaryButton(
                texto: 'Crear partido nuevo',
                icono: Icons.add,
                expandido: true,
                onPressed: () {
                  Navigator.of(sheet).pop();
                  Rutas.abrir<void>(context, const CreateMatchPage());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final j = s.jugador(jugadorId);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: j == null
          ? const MarcoPagina(
              child: EmptyState(
                titulo: 'No encontramos a este jugador.',
                texto: 'Puede que haya desactivado su perfil.',
                icono: Icons.person_off_outlined,
              ),
            )
          : SingleChildScrollView(
              child: MarcoPagina(
                max: 920,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 56),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PlayerProfileHeader(jugador: j),
                      const SizedBox(height: 28),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 200,
                            child: FriendAction(
                              expandido: true,
                              estado: s.estado(j.id),
                              onAnadir: () => Acciones.anadirAmigo(context, j),
                              onCancelar: () => Acciones.cancelarSolicitud(context, j),
                              onAceptar: () => Acciones.aceptar(context, j),
                              onRechazar: () => Acciones.rechazar(context, j),
                            ),
                          ),
                          SecondaryButton(texto: 'Enviar mensaje', icono: Icons.chat_bubble_outline, onPressed: () => escribir(context, j)),
                          SecondaryButton(texto: 'Invitar a partido', icono: Icons.sports_tennis_outlined, onPressed: () => _invitar(context, j)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SeccionSobreMi(bio: j.bio),
                      LayoutBuilder(
                        builder: (context, c) {
                          final dos = c.maxWidth >= 720;
                          final izq = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [SeccionDeportes(jugador: j), SeccionDisponibilidad(franjas: j.franjas)],
                          );
                          final der = SeccionEstadisticas(jugador: j);
                          return dos
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [Expanded(child: izq), const SizedBox(width: 56), Expanded(child: der)],
                                )
                              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [izq, der]);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
