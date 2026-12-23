import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import '../utils/responsive.dart';

/// Cambio de pantalla de toda la app. En tablet y ordenador, un fundido corto sin
/// desplazamiento; en móvil, el gesto propio del teléfono (en iPhone, deslizar para volver).
class TransicionLigaria extends PageTransitionsBuilder {
  const TransicionLigaria();

  static const tema = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: TransicionLigaria(),
      TargetPlatform.iOS: TransicionLigaria(),
      TargetPlatform.windows: TransicionLigaria(),
      TargetPlatform.macOS: TransicionLigaria(),
      TargetPlatform.linux: TransicionLigaria(),
    },
  );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (Bp.esTablet(context)) {
      // Las pantallas con menú animan solo su contenido (ver [Aparicion]).
      return route is RutaConMenu ? child : FadeTransition(opacity: animation, child: child);
    }
    final movil = switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => const CupertinoPageTransitionsBuilder(),
      _ => const FadeForwardsPageTransitionsBuilder(),
    };
    return movil.buildTransitions(route, context, animation, secondaryAnimation, child);
  }
}

/// Pantalla que conserva el menú lateral mientras cambia el contenido.
class RutaConMenu<R> extends MaterialPageRoute<R> {
  RutaConMenu({required super.builder});

  bool get _ancha => Bp.esTablet(navigator!.context);

  @override
  Duration get transitionDuration => _ancha ? Aparicion.entrada : const Duration(milliseconds: 400);

  @override
  Duration get reverseTransitionDuration => _ancha ? Aparicion.salida : const Duration(milliseconds: 350);
}

/// Contenido de una [RutaConMenu]: al entrar aparece sobre fondo liso, para que no se mezcle con
/// la pantalla anterior; al volver se desvanece.
class Aparicion extends StatelessWidget {
  const Aparicion({super.key, required this.child});
  final Widget child;

  static const entrada = Duration(milliseconds: 200);
  static const salida = Duration(milliseconds: 120);

  @override
  Widget build(BuildContext context) {
    final a = ModalRoute.of(context)!.animation!;
    final quieto = !Bp.esTablet(context) || MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (context, child) {
        final saliendo = a.status == AnimationStatus.reverse;
        final v = quieto ? 1.0 : a.value;
        return Opacity(
          opacity: saliendo ? v : 1,
          child: ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Opacity(opacity: saliendo ? 1 : Curves.easeOut.transform(v), child: child),
          ),
        );
      },
    );
  }
}

/// Apartados del shell: al cambiar, el nuevo aparece igual que una pantalla. Conserva el estado
/// de todos.
class ApartadosSuaves extends StatefulWidget {
  const ApartadosSuaves({super.key, required this.indice, required this.children});
  final int indice;
  final List<Widget> children;

  @override
  State<ApartadosSuaves> createState() => _ApartadosSuavesState();
}

class _ApartadosSuavesState extends State<ApartadosSuaves> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Aparicion.entrada, value: 1);
  late final _opacidad = _c.drive(CurveTween(curve: Curves.easeOut));

  @override
  void didUpdateWidget(ApartadosSuaves old) {
    super.didUpdateWidget(old);
    if (old.indice != widget.indice && !MediaQuery.disableAnimationsOf(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacidad,
    child: IndexedStack(index: widget.indice, children: widget.children),
  );
}
