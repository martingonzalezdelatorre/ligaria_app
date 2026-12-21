import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/botones.dart';
import '../../../core/widgets/entradas.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/comunidad_store.dart';
import '../../community/application/scope.dart';
import '../../community/presentation/jugador_fila.dart';
import 'filtros_jugadores.dart';

/// Descubrir jugadores: búsqueda, orden y filtros. En escritorio los filtros pasan a una
/// columna lateral fija (sin panel inferior); en móvil se abren en un panel inferior.
class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});
  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final _texto = TextEditingController();

  static const _ordenes = [Orden.cercanos, Orden.nivelSimilar, Orden.activos, Orden.nuevos];
  static const _etiquetas = [T.ordCercanos, T.ordNivel, T.ordActivos, T.ordNuevos];

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    return SingleChildScrollView(
      key: const PageStorageKey('discover'),
      child: MarcoPagina(
        child: LayoutBuilder(
          builder: (context, c) {
            final lateral = c.maxWidth >= 900;
            final resultados = s.resultados;
            final principal = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SearchField(
                  hint: T.descubrirBuscar,
                  controller: _texto,
                  onChanged: s.buscar,
                ),
                const SizedBox(height: 20),
                EditorialTabs(
                  etiquetas: _etiquetas,
                  indice: _ordenes.indexOf(s.orden),
                  onChanged: (i) => s.ordenar(_ordenes[i]),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        resultados.length == 1 ? '1 jugador' : '${resultados.length} jugadores',
                        style: Tipo.secundario,
                      ),
                    ),
                    if (!lateral)
                      LgFilterChip(
                        texto: s.filtros.activos > 0 ? '${T.filtros} · ${s.filtros.activos}' : T.filtros,
                        icono: Icons.tune,
                        seleccionado: s.filtros.activos > 0,
                        onTap: () => mostrarFiltrosJugadores(context),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: resultados.isEmpty
                      ? EmptyState(
                          key: const ValueKey('vacio'),
                          titulo: T.sinResultadosTitulo,
                          texto: T.sinResultadosTexto,
                          icono: Icons.search_off,
                          accion: s.filtros.activos > 0 ? T.limpiar : null,
                          onAccion: () => s.filtrar(FiltrosJugadores.ninguno),
                        )
                      : Column(
                          key: ValueKey('lista-${s.orden.name}-${resultados.length}'),
                          children: [
                            const Divider(),
                            for (final j in resultados)
                              JugadorFila(jugador: j, mostrarDisponibilidad: true),
                          ],
                        ),
                ),
                const SizedBox(height: 48),
              ],
            );
            return Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EditorialTitle(
                    T.descubrirTitulo,
                    enfasis: 'jugadores.',
                    sobretitulo: 'Descubrir',
                    tam: 52,
                  ),
                  const SizedBox(height: 32),
                  if (lateral)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 280,
                          child: _FiltrosLaterales(store: s),
                        ),
                        const SizedBox(width: 48),
                        Expanded(child: principal),
                      ],
                    )
                  else
                    principal,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FiltrosLaterales extends StatelessWidget {
  const _FiltrosLaterales({required this.store});
  final ComunidadStore store;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(child: Eyebrow(T.filtros)),
          if (store.filtros.activos > 0)
            InlineAction(texto: T.limpiar, onTap: () => store.filtrar(FiltrosJugadores.ninguno)),
        ],
      ),
      const Divider(color: Paleta.verde),
      FiltrosJugadoresForm(valor: store.filtros, onChanged: store.filtrar),
    ],
  );
}
