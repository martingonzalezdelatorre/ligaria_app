import 'package:flutter/material.dart';

/// Zona de contenido de la pantalla ancha (tablet, navegador, escritorio) con su propio [Navigator].
///
/// Todas las pantallas que se abren desde el contenido con `Navigator.of(context).push(...)`
/// (detalle de liga, resultados, ajustes…) se apilan aquí dentro, así que el menú lateral
/// permanente nunca desaparece. En móvil no se usa y esas pantallas ocupan toda la pantalla.
///
/// [inicio] es la página raíz (el área activa). Se declara con `pages`, de modo que se actualiza
/// al reconstruirse el padre sin perder las pantallas que el usuario haya abierto encima.
class NavegadorContenido extends StatefulWidget {
  const NavegadorContenido({
    super.key,
    required this.claveNavegador,
    required this.idPagina,
    required this.inicio,
  });

  /// Para abrir pantallas desde fuera (menú: cuenta, tutorial) y volver a la raíz.
  final GlobalKey<NavigatorState> claveNavegador;

  /// Identifica la página raíz: si cambia (otra área), se descarta lo abierto encima.
  final String idPagina;

  final Widget inicio;

  @override
  State<NavegadorContenido> createState() => _NavegadorContenidoState();
}

class _NavegadorContenidoState extends State<NavegadorContenido> {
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
    // Con una pantalla abierta, «atrás» (gesto o botón del sistema) la cierra en vez de salir de la app.
    return NavigatorPopHandler<void>(
      enabled: _puedeVolver,
      onPopWithResult: (_) => widget.claveNavegador.currentState?.maybePop(),
      child: Navigator(
        key: widget.claveNavegador,
        observers: [_observador],
        pages: [
          MaterialPage<void>(
            key: ValueKey(widget.idPagina),
            child: widget.inicio,
          ),
        ],
        onDidRemovePage: (_) {},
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
