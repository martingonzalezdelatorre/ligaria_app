import 'package:flutter/material.dart';
import 'theme.dart';

/// Una sección de un área (icono + etiqueta + contenido).
class SeccionArea {
  const SeccionArea(
    this.icono,
    this.etiqueta,
    this.contenido, {
    this.iconoActivo,
  });
  final IconData icono;
  final IconData? iconoActivo;
  final String etiqueta;
  final Widget contenido;
}

/// Navegación de secciones adaptable: barra inferior flotante en móvil y píldoras arriba en pantallas anchas.
///
/// Con [seleccion] otro widget puede cambiar de sección (p. ej. una guía de primeros pasos):
/// al asignar un índice a ese notificador se abre esa sección.
class AreaTabs extends StatefulWidget {
  const AreaTabs({super.key, required this.secciones, this.seleccion});
  final List<SeccionArea> secciones;
  final ValueNotifier<int>? seleccion;
  @override
  State<AreaTabs> createState() => _AreaTabsState();
}

class _AreaTabsState extends State<AreaTabs> {
  int _i = 0;

  /// Un navegador interno por sección (solo en pantalla ancha): las pantallas que se abren desde
  /// el contenido se apilan debajo de las pestañas, que no desaparecen.
  final _navegadores = <int, GlobalKey<NavigatorState>>{};

  @override
  void initState() {
    super.initState();
    widget.seleccion?.addListener(_alCambiarSeleccion);
  }

  @override
  void didUpdateWidget(AreaTabs old) {
    super.didUpdateWidget(old);
    if (old.seleccion != widget.seleccion) {
      old.seleccion?.removeListener(_alCambiarSeleccion);
      widget.seleccion?.addListener(_alCambiarSeleccion);
    }
  }

  @override
  void dispose() {
    widget.seleccion?.removeListener(_alCambiarSeleccion);
    super.dispose();
  }

  /// Elección de la persona: se refleja en [AreaTabs.seleccion] para que pueda repetirse el mismo salto.
  void _elegir(int i) {
    // Pulsar la sección activa cierra lo abierto debajo y vuelve a su pantalla principal.
    if (i == _i) _navegadores[i]?.currentState?.popUntil((r) => r.isFirst);
    setState(() => _i = i);
    widget.seleccion?.value = i;
  }

  void _alCambiarSeleccion() {
    final i = widget.seleccion!.value;
    if (i != _i && i >= 0 && i < widget.secciones.length) {
      setState(() => _i = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.secciones;
    final ancha = MediaQuery.sizeOf(context).width >= Pantalla.compacta + 120;
    Widget animado(Widget hijo) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: KeyedSubtree(key: ValueKey(_i), child: hijo),
    );
    if (ancha) {
      return Column(
        children: [
          _Pildoras(secciones: s, indice: _i, onSelect: _elegir),
          Expanded(
            child: animado(
              _NavegadorSeccion(
                claveNavegador: _navegadores.putIfAbsent(
                  _i,
                  () => GlobalKey<NavigatorState>(),
                ),
                inicio: s[_i].contenido,
              ),
            ),
          ),
        ],
      );
    }
    final cuerpo = animado(s[_i].contenido);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: cuerpo,
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          decoration: BoxDecoration(
            color: esPlana(context) ? Colors.white : cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: esPlana(context) ? .12 : .4,
                ),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: NavigationBar(
              height: 68,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              indicatorColor: cs.primaryContainer,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: _i,
              onDestinationSelected: _elegir,
              destinations: [
                for (final x in s)
                  NavigationDestination(
                    icon: Icon(x.icono),
                    selectedIcon: Icon(
                      x.iconoActivo ?? x.icono,
                      color: cs.primary,
                    ),
                    label: x.etiqueta,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Contenido de una sección con su propio [Navigator] (pantalla ancha): lo que se abre con
/// `Navigator.of(context).push(...)` (fichas, detalles…) queda debajo de las pestañas.
class _NavegadorSeccion extends StatefulWidget {
  const _NavegadorSeccion({required this.claveNavegador, required this.inicio});
  final GlobalKey<NavigatorState> claveNavegador;
  final Widget inicio;

  @override
  State<_NavegadorSeccion> createState() => _NavegadorSeccionState();
}

class _NavegadorSeccionState extends State<_NavegadorSeccion> {
  late final _Observador _observador = _Observador(_actualizar);
  bool _puedeVolver = false;

  /// El Navigator avisa en mitad de un cambio de rutas: se consulta ya pasado el fotograma.
  void _actualizar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final puede = widget.claveNavegador.currentState?.canPop() ?? false;
      if (puede != _puedeVolver) setState(() => _puedeVolver = puede);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Con una pantalla abierta, «atrás» la cierra en vez de salir de la sección.
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    const radio = BorderRadius.all(Radius.circular(20));
    return NavigatorPopHandler<void>(
      enabled: _puedeVolver,
      onPopWithResult: (_) => widget.claveNavegador.currentState?.maybePop(),
      // Con una pantalla abierta, se ve como una tarjeta: esquinas suaves y una sombra leve sobre el fondo.
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        margin: _puedeVolver
            ? const EdgeInsets.fromLTRB(12, 0, 12, 12)
            : EdgeInsets.zero,
        decoration: BoxDecoration(
          borderRadius: radio,
          boxShadow: _puedeVolver
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: oscuro ? .35 : .08),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: ClipRRect(
          borderRadius: _puedeVolver ? radio : BorderRadius.zero,
          child: Navigator(
            key: widget.claveNavegador,
            observers: [_observador],
            pages: [MaterialPage<void>(child: widget.inicio)],
            onDidRemovePage: (_) {},
          ),
        ),
      ),
    );
  }
}

class _Observador extends NavigatorObserver {
  _Observador(this._alCambiar);
  final VoidCallback _alCambiar;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _alCambiar();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _alCambiar();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _alCambiar();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _alCambiar();
}

class _Pildoras extends StatefulWidget {
  const _Pildoras({
    required this.secciones,
    required this.indice,
    required this.onSelect,
  });
  final List<SeccionArea> secciones;
  final int indice;
  final ValueChanged<int> onSelect;

  @override
  State<_Pildoras> createState() => _PildorasState();
}

class _PildorasState extends State<_Pildoras> {
  late final _claves = List.generate(
    widget.secciones.length,
    (_) => GlobalKey(),
  );

  /// Si la sección elegida (a mano o desde otro widget) queda fuera de la barra, la desplaza hasta verla.
  @override
  void didUpdateWidget(_Pildoras old) {
    super.didUpdateWidget(old);
    if (old.indice != widget.indice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.indice >= _claves.length) return;
        final c = _claves[widget.indice].currentContext;
        if (c != null) {
          Scrollable.ensureVisible(
            c,
            duration: const Duration(milliseconds: 250),
            alignment: .5,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final secciones = widget.secciones;
    final indice = widget.indice;
    final onSelect = widget.onSelect;
    final cs = Theme.of(context).colorScheme;
    final tema = Theme.of(context).textTheme;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final plana = esPlana(context);
    final relleno = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [cs.primary, Color.lerp(cs.primary, acentoSuaveDe(context), .4)!],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: plana
                ? null
                : BoxDecoration(
                    color: oscuro
                        ? cs.surfaceContainerHigh
                        : Colors.white.withValues(alpha: .92),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: oscuro
                          ? Colors.white.withValues(alpha: .08)
                          : cs.primary.withValues(alpha: .12),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: oscuro
                            ? Colors.black.withValues(alpha: .3)
                            : cs.primary.withValues(alpha: .10),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
            child: Row(
              children: [
                for (var i = 0; i < secciones.length; i++)
                  Padding(
                    key: _claves[i],
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        hoverColor: cs.primary.withValues(alpha: .08),
                        onTap: () => onSelect(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          decoration: plana
                              ? BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      width: 2,
                                      color: i == indice
                                          ? cs.primary
                                          : Colors.transparent,
                                    ),
                                  ),
                                )
                              : BoxDecoration(
                                  gradient: i == indice ? relleno : null,
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: i == indice
                                      ? [
                                          BoxShadow(
                                            color: cs.primary.withValues(
                                              alpha: .34,
                                            ),
                                            blurRadius: 14,
                                            offset: const Offset(0, 5),
                                          ),
                                        ]
                                      : null,
                                ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                i == indice
                                    ? (secciones[i].iconoActivo ??
                                          secciones[i].icono)
                                    : secciones[i].icono,
                                size: 18,
                                color: i == indice
                                    ? (plana ? cs.primary : cs.onPrimary)
                                    : cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                secciones[i].etiqueta,
                                style: tema.labelLarge?.copyWith(
                                  fontWeight: i == indice
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: i == indice
                                      ? (plana ? cs.primary : cs.onPrimary)
                                      : cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
