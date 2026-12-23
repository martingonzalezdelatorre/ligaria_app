import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/ancho.dart';
import '../../../core/widgets/estados.dart';
import '../../community/application/comunidad_store.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/jugador_ancho.dart';
import 'filtros_jugadores.dart';

/// Descubrir: los filtros habituales en una fila y los jugadores en
/// columnas.
class DiscoverAncha extends StatefulWidget {
  const DiscoverAncha({super.key});

  @override
  State<DiscoverAncha> createState() => _DiscoverAnchaState();
}

class _DiscoverAnchaState extends State<DiscoverAncha> {
  final _texto = TextEditingController();

  static const _ordenes = {
    Orden.cercanos: 'Más cercanos',
    Orden.nivelSimilar: 'Nivel similar',
    Orden.activos: 'Más activos',
    Orden.nuevos: 'Nuevos',
  };

  static const _franjas = {
    Franja.entreSemana: 'Entre semana',
    Franja.finesDeSemana: 'Fines de semana',
    Franja.mananas: 'Mañanas',
    Franja.tardes: 'Tardes',
  };

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final f = s.filtros;
    final lista = s.resultados;
    final cuantos = lista.length == 1 ? '1 jugador' : '${lista.length} jugadores';
    // Sexo, edad y mano solo están en «Más filtros».
    final otros = [f.genero != null, f.edadActiva, f.mano != null].where((b) => b).length;
    return PaginaAncha(
      key: const PageStorageKey('discover-ancha'),
      separacion: 32,
      children: [
        CabeceraAncha(
          titulo: 'Descubrir jugadores',
          detalle: '$cuantos cerca de ${s.yo.localidad}',
          lado: BuscadorAncho(pista: 'Nombre o localidad', controller: _texto, onChanged: s.buscar),
        ),
        const SizedBox.shrink(),
        FilaDeslizable(
          children: [
            FiltroAncho<Disciplina?>(
              nombre: 'Deporte',
              opciones: {null: 'Todos los deportes', for (final d in Disciplina.values) d: Formato.deporte(d)},
              valor: f.deporte,
              onChanged: (v) => s.filtrar(f.copyWith(deporte: v)),
            ),
            FiltroAncho<RangeValues>(
              nombre: 'Nivel',
              opciones: {
                const RangeValues(1, 7): 'Cualquier nivel',
                const RangeValues(1, 2.5): 'Iniciación, hasta 2,5',
                const RangeValues(3, 4.5): 'Intermedio, 3,0 a 4,5',
                const RangeValues(5, 7): 'Avanzado, desde 5,0',
              },
              valor: f.nivel,
              texto: 'Nivel ${Formato.nivel(f.nivel.start)} a ${Formato.nivel(f.nivel.end)}',
              onChanged: (v) => s.filtrar(f.copyWith(nivel: v)),
            ),
            FiltroAncho<int>(
              nombre: 'Distancia',
              opciones: const {50: 'Cualquier distancia', 3: 'Hasta 3 km', 5: 'Hasta 5 km', 10: 'Hasta 10 km', 25: 'Hasta 25 km'},
              valor: f.distanciaMaxKm.round(),
              texto: 'Hasta ${f.distanciaMaxKm.round()} km',
              onChanged: (v) => s.filtrar(f.copyWith(distanciaMaxKm: v.toDouble())),
            ),
            FiltroAncho<int>(
              nombre: 'Disponibilidad',
              opciones: {-1: 'Cualquier horario', for (final e in _franjas.entries) e.key.index: e.value},
              // Con varias franjas a la vez no coincide ninguna opción suelta.
              valor: switch (f.franjas.length) {
                0 => -1,
                1 => f.franjas.first.index,
                _ => -2,
              },
              texto: '${f.franjas.length} horarios',
              onChanged: (v) => s.filtrar(f.copyWith(franjas: {if (v >= 0) Franja.values[v]})),
            ),
            PildoraAncha(
              texto: otros > 0 ? 'Más filtros ($otros)' : 'Más filtros',
              activa: otros > 0,
              icono: Icons.tune,
              onTap: () => mostrarFiltrosJugadores(context),
            ),
            if (f.activos > 0) EnlaceAncho(T.limpiar, onTap: () => s.filtrar(FiltrosJugadores.ninguno)),
          ],
        ),
        PestanasAnchas(
          textos: _ordenes.values.toList(),
          indice: _ordenes.keys.toList().indexOf(s.orden),
          onChanged: (i) => s.ordenar(_ordenes.keys.elementAt(i)),
        ),
        if (lista.isEmpty)
          EmptyState(
            titulo: T.sinResultadosTitulo,
            texto: T.sinResultadosTexto,
            icono: Icons.search_off,
            accion: f.activos > 0 ? T.limpiar : null,
            onAccion: () => s.filtrar(FiltrosJugadores.ninguno),
          )
        else
          RejillaAncha(
            minimo: 325,
            huecoX: 32,
            huecoY: 20,
            children: [for (final j in lista) JugadorAncho(key: ValueKey(j.id), jugador: j)],
          ),
      ],
    );
  }
}
