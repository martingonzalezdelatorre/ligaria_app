import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/actividad_row.dart';
import '../../../core/widgets/entradas.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/jugador_widgets.dart';
import '../../../core/widgets/partido_widgets.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import '../../community/presentation/jugador_fila.dart';
import '../../discover/presentation/filtros_jugadores.dart';

/// Inicio — Community Discovery. Composición editorial asimétrica: en móvil una columna; en
/// escritorio, columna principal (descubrimiento) y columna lateral (actividad y partidos).
class HomePage extends StatelessWidget {
  const HomePage({super.key, this.activa = true});
  final bool activa;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: const PageStorageKey('home'),
    child: MarcoPagina(
      child: LayoutBuilder(
        builder: (context, c) {
          final dosColumnas = c.maxWidth >= 900;
          if (!dosColumnas) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Portada(grande: c.maxWidth >= 600),
                const _Cercanos(),
                const _Destacados(),
                const _Actividad(),
                const _Partidos(),
                const _Lema(),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    flex: 7,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [_Portada(grande: true), _Cercanos(), _Destacados()],
                    ),
                  ),
                  const SizedBox(width: 56),
                  const Expanded(
                    flex: 4,
                    child: Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [_Actividad(), _Partidos()],
                      ),
                    ),
                  ),
                ],
              ),
              const _Lema(),
            ],
          );
        },
      ),
    ),
  );
}

class _Portada extends StatelessWidget {
  const _Portada({required this.grande});
  final bool grande;

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final f = s.filtros;
    return Padding(
      padding: EdgeInsets.only(top: grande ? 40 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(grande ? 28 : 20),
            decoration: BoxDecoration(
              color: Paleta.verde,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    T.inicioTitulo,
                    style: Tipo.titulo(30, color: Colors.white).copyWith(fontSize: grande ? 32 : 26),
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Text(
                    T.inicioSub,
                    style: Tipo.cuerpo.copyWith(fontSize: 14, color: Colors.white.withValues(alpha: .8)),
                  ),
                ),
                const SizedBox(height: 18),
                SearchField(
                  hint: T.inicioBuscar,
                  soloLectura: true,
                  onTap: () => context.irAPestana(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilterChipRow(
            children: [
              LgFilterChip(
                texto: T.tenis,
                seleccionado: f.deporte == Disciplina.tenis,
                onTap: () => s.alternarDeporte(Disciplina.tenis),
              ),
              LgFilterChip(
                texto: T.padel,
                seleccionado: f.deporte == Disciplina.padel,
                onTap: () => s.alternarDeporte(Disciplina.padel),
              ),
              LgFilterChip(
                texto: T.pickleball,
                seleccionado: f.deporte == Disciplina.pickleball,
                onTap: () => s.alternarDeporte(Disciplina.pickleball),
              ),
              LgFilterChip(
                texto: f.distanciaActiva ? 'Hasta ${f.distanciaMaxKm.round()} km' : T.ubicacion,
                icono: Icons.place_outlined,
                desplegable: true,
                seleccionado: f.distanciaActiva,
                onTap: () => mostrarFiltrosJugadores(context),
              ),
              LgFilterChip(
                texto: f.nivelActivo ? 'Nivel filtrado' : T.nivel,
                desplegable: true,
                seleccionado: f.nivelActivo,
                onTap: () => mostrarFiltrosJugadores(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Cercanos extends StatelessWidget {
  const _Cercanos();

  @override
  Widget build(BuildContext context) {
    final lista = context.comunidad.cercanosFiltrados.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(T.secCerca, accion: T.verTodos, onAccion: () => context.irAPestana(1)),
        if (lista.isEmpty)
          const EmptyState(
            titulo: T.sinResultadosTitulo,
            texto: T.sinResultadosTexto,
            icono: Icons.search_off,
          )
        else
          for (final j in lista) JugadorFila(jugador: j, mostrarDisponibilidad: true),
      ],
    );
  }
}

class _Destacados extends StatelessWidget {
  const _Destacados();

  @override
  Widget build(BuildContext context) {
    final lista = context.comunidad.destacados;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(T.secDestacados),
        const SizedBox(height: 20),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: lista.length,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (_, i) => PlayerTile(
              jugador: lista[i],
              onTap: () => Acciones.verPerfil(context, lista[i].id),
            ),
          ),
        ),
      ],
    );
  }
}

class _Actividad extends StatelessWidget {
  const _Actividad();

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(T.secActividad),
        for (final a in s.actividad)
          if (s.jugador(a.jugadorId) case final j?)
            ActivityRow(
              actividad: a,
              jugador: j,
              onTap: () => a.partidoId != null
                  ? Acciones.verPartido(context, a.partidoId!)
                  : Acciones.verPerfil(context, j.id),
            ),
      ],
    );
  }
}

class _Partidos extends StatelessWidget {
  const _Partidos();

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final lista = s.proximos.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(T.secProximoPartido, accion: 'Ver partidos', onAccion: () => context.irAPestana(2)),
        for (final p in lista)
          MatchRow(partido: p, compacta: true, onTap: () => Acciones.verPartido(context, p.id)),
      ],
    );
  }
}

/// Firma tipográfica de la marca al final de Inicio.
class _Lema extends StatelessWidget {
  const _Lema();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Text(
      'Discover players. Find your people. Play together.',
      style: Tipo.secundario,
    ),
  );
}
