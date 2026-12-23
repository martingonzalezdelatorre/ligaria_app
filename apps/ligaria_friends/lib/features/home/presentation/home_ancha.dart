import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/ancho.dart';
import '../../../core/widgets/pistas.dart';
import '../../community/application/comunidad_store.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import '../../community/presentation/jugador_ancho.dart';
import '../../matches/presentation/create_match_page.dart';
import '../../shell/marco_escritorio.dart';

/// Inicio: primero el partido al que le falta gente, luego los demás, y
/// debajo jugadores cercanos y actividad.
class HomeAncha extends StatelessWidget {
  const HomeAncha({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final ahora = DateTime.now();
    final partidos = [
      for (final p in s.proximos)
        if (p.inicio.isAfter(ahora)) p,
    ];
    final cercanos = SeccionAncha(
      titulo: T.secCerca,
      enlace: T.verTodos,
      onEnlace: () => context.irAPestana(1),
      child: Column(
        children: [
          for (final j in s.cercanos.take(4))
            Padding(padding: const EdgeInsets.only(bottom: 10), child: JugadorAncho(jugador: j)),
        ],
      ),
    );
    final actividad = SeccionAncha(titulo: T.secActividad, child: _Actividad(store: s));
    return PaginaAncha(
      key: const PageStorageKey('home-ancha'),
      children: [
        CabeceraAncha(
          titulo: 'Juega esta semana',
          detalle: 'Partidos con plaza y jugadores cerca de ${s.yo.localidad}',
          lado: BuscadorAncho(pista: 'Buscar jugadores', onTap: () => context.irAPestana(1)),
        ),
        if (partidos.isEmpty)
          BandaAncha(
            titulo: 'Ahora no hay partidos con plaza',
            texto: 'Crea el tuyo y se apuntará gente de tu comunidad.',
            accion: BotonAncho(
              T.crearPartido,
              onPressed: () => Rutas.abrir<void>(context, const CreateMatchPage(), destino: Destino.crear),
            ),
          )
        else
          _Destacado(partido: partidos.first, store: s),
        if (partidos.length > 1)
          SeccionAncha(
            titulo: 'Más partidos con plaza',
            enlace: T.verTodos,
            onEnlace: () => context.irAPestana(2),
            child: RejillaAncha(
              minimo: 300,
              sinSobrantes: true,
              children: [
                for (final p in partidos.skip(1).take(3))
                  TarjetaPartido(
                    partido: p,
                    jugadores: s.jugadoresDe(p),
                    onTap: () => Acciones.verPartido(context, p.id),
                  ),
              ],
            ),
          ),
        LayoutBuilder(
          builder: (context, c) => c.maxWidth < 820
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [cercanos, const SizedBox(height: 56), actividad],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 8, child: cercanos),
                    const SizedBox(width: 64),
                    Expanded(flex: 7, child: actividad),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Destacado extends StatelessWidget {
  const _Destacado({required this.partido, required this.store});
  final Partido partido;
  final ComunidadStore store;

  @override
  Widget build(BuildContext context) {
    final p = partido;
    void ver() => Acciones.verPartido(context, p.id);
    final precio = p.precio == null ? 'Gratis' : '${Formato.precio(p.precio!)} por jugador';
    return LayoutBuilder(
      builder: (context, c) {
        final apilado = c.maxWidth < 760;
        final textos = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(Formato.cuando(p.inicio), style: Ancho.texto(15, peso: FontWeight.w600, color: Paleta.verde)),
            const SizedBox(height: 10),
            Semantics(
              header: true,
              child: Text(
                p.libres == 1 ? 'Falta uno para jugar' : 'Faltan ${p.libres} para jugar',
                style: Ancho.titulo(c.maxWidth < 1000 ? 26 : 30),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${p.titulo} en ${p.club}.\n${Formato.nivelDe(p)}. $precio.',
              style: Ancho.texto(15, color: const Color(0xFF3E4F47)),
            ),
            const SizedBox(height: 28),
            BotonAncho('Ver y unirme', tono: TonoBoton.naranja, onPressed: ver),
          ],
        );
        final pista = PistaCenital(
          partido: p,
          jugadores: store.jugadoresDe(p),
          alto: Ancho.estrecho(context) ? 210 : 236,
          onJugador: (j) => Acciones.verPerfil(context, j.id),
        );
        return Container(
          padding: EdgeInsets.all(Ancho.estrecho(context) ? 18 : (apilado ? 24 : 36)),
          decoration: BoxDecoration(color: Ancho.suave, borderRadius: BorderRadius.circular(28)),
          child: apilado
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [textos, const SizedBox(height: 28), pista],
                )
              : Row(
                  children: [
                    Expanded(flex: 4, child: textos),
                    const SizedBox(width: 48),
                    Expanded(flex: 5, child: pista),
                  ],
                ),
        );
      },
    );
  }
}

class _Actividad extends StatelessWidget {
  const _Actividad({required this.store});
  final ComunidadStore store;

  static String _frase(Actividad a) => switch (a.tipo) {
    TipoActividad.partidoCreado => 'ha creado «${a.detalle}»',
    TipoActividad.unidoAGrupo => 'se ha unido al grupo «${a.detalle}»',
    TipoActividad.nuevoAmigo => 'y ${a.detalle} ya son amigos',
    TipoActividad.partidoOrganizado => 'ha organizado «${a.detalle}»',
  };

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final a in store.actividad.take(4))
        if (store.jugador(a.jugadorId) case final j?)
          InkWell(
            onTap: () => a.partidoId != null
                ? Acciones.verPartido(context, a.partidoId!)
                : Acciones.verPerfil(context, j.id),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarAncho(j, tam: 48),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            style: Ancho.texto(14),
                            children: [
                              TextSpan(text: j.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
                              TextSpan(text: ' ${_frase(a)}'),
                            ],
                          ),
                        ),
                        Text(Formato.hace(a.hace), style: Ancho.texto(14, color: Ancho.gris)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    ],
  );
}
