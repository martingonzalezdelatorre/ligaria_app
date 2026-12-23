import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/ancho.dart';
import '../../../core/widgets/estados.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import '../../community/presentation/jugador_ancho.dart';
import '../../players/presentation/player_profile_page.dart';

/// Amigos: las solicitudes por contestar arriba y a la vista.
class FriendsAncha extends StatefulWidget {
  const FriendsAncha({super.key});

  @override
  State<FriendsAncha> createState() => _FriendsAnchaState();
}

class _FriendsAnchaState extends State<FriendsAncha> {
  final _texto = TextEditingController();
  int _tab = 0;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final q = _texto.text.trim().toLowerCase();
    final amigos = s.amigos, recibidas = s.recibidas, enviadas = s.enviadas, sugerencias = s.sugerencias;
    final lista = [
      for (final j in [amigos, enviadas, sugerencias][_tab])
        if (q.isEmpty || '${j.nombre} ${j.localidad}'.toLowerCase().contains(q)) j,
    ];
    final cuantos = amigos.length == 1 ? '1 amigo' : '${amigos.length} amigos';
    final pendientes = switch (recibidas.length) {
      0 => '',
      1 => ' y 1 solicitud por contestar',
      final n => ' y $n solicitudes por contestar',
    };
    return PaginaAncha(
      key: const PageStorageKey('amigos-ancha'),
      children: [
        CabeceraAncha(
          titulo: 'Amigos',
          detalle: '$cuantos$pendientes',
          lado: BuscadorAncho(pista: 'Nombre o localidad', controller: _texto, onChanged: (_) => setState(() {})),
        ),
        if (recibidas.isNotEmpty)
          SeccionAncha(
            titulo: 'Quieren ser tus amigos',
            child: RejillaAncha(
              minimo: 400,
              huecoX: 24,
              huecoY: 24,
              children: [for (final j in recibidas) _Solicitud(j)],
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PestanasAnchas(
              textos: [
                'Mis amigos (${amigos.length})',
                enviadas.isEmpty ? 'Enviadas' : 'Enviadas (${enviadas.length})',
                T.tabSugerencias,
              ],
              indice: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 28),
            if (lista.isEmpty)
              _vacio(q)
            else
              RejillaAncha(
                minimo: 380,
                huecoX: 48,
                huecoY: 20,
                children: [
                  for (final j in lista)
                    JugadorAncho(
                      key: ValueKey(j.id),
                      jugador: j,
                      detalle: _tab == 0 ? 'Última vez: ${j.ultimaActividad.toLowerCase()}' : null,
                      onEscribir: () => PlayerProfilePage.escribir(context, j),
                    ),
                ],
              ),
          ],
        ),
        if (_tab == 0 && sugerencias.isNotEmpty)
          SeccionAncha(
            titulo: 'Con quién puedes jugar',
            enlace: 'Descubrir más',
            onEnlace: () => context.irAPestana(1),
            child: RejillaAncha(
              minimo: 380,
              huecoX: 48,
              huecoY: 20,
              sinSobrantes: true,
              children: [for (final j in sugerencias.take(2)) JugadorAncho(key: ValueKey(j.id), jugador: j)],
            ),
          ),
      ],
    );
  }

  Widget _vacio(String q) {
    if (q.isNotEmpty) {
      return EmptyState(titulo: 'Sin coincidencias.', texto: 'No hay nadie que coincida con «$q».', icono: Icons.search_off);
    }
    final (titulo, texto) = switch (_tab) {
      0 => (T.vacioAmigosTitulo, T.vacioAmigosTexto),
      1 => ('No has enviado solicitudes.', 'Encuentra jugadores con tu nivel y escríbeles primero.'),
      _ => ('Sin sugerencias por ahora.', 'Busca jugadores por nivel, zona u horario.'),
    };
    return EmptyState(
      titulo: titulo,
      texto: texto,
      accion: T.descubrirJugadores,
      onAccion: () => context.irAPestana(1),
    );
  }
}

class _Solicitud extends StatelessWidget {
  const _Solicitud(this.jugador);
  final Jugador jugador;

  @override
  Widget build(BuildContext context) {
    final j = jugador;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Ancho.suave, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => Acciones.verPerfil(context, j.id),
            borderRadius: BorderRadius.circular(16),
            child: Row(
              children: [
                AvatarAncho(j, tam: 68),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(j.nombre, style: Ancho.texto(16, peso: FontWeight.w600, alto: 1.3)),
                      Text(
                        '${Formato.deporte(j.deporte)}, nivel ${Formato.nivel(j.nivel)}',
                        style: Ancho.texto(14, color: Ancho.gris),
                      ),
                      Text('${j.localidad}, ${Formato.distancia(j.distanciaKm)}', style: Ancho.texto(14, color: Ancho.gris)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: BotonAncho(T.aceptar, onPressed: () => Acciones.aceptar(context, j))),
              const SizedBox(width: 10),
              Expanded(
                child: BotonAncho(T.rechazar, tono: TonoBoton.contorno, onPressed: () => Acciones.rechazar(context, j)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
