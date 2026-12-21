import 'package:flutter/material.dart';

/// Puntos de ruptura del diseño. Móvil primero.
abstract final class Bp {
  static const tablet = 720.0;
  static const escritorio = 1080.0;
  static const contenidoMax = 1180.0;

  static bool esTablet(BuildContext c) => MediaQuery.sizeOf(c).width >= tablet;
  static bool esEscritorio(BuildContext c) => MediaQuery.sizeOf(c).width >= escritorio;

  /// Margen lateral según ancho.
  static double margen(double ancho) => ancho >= escritorio ? 48 : (ancho >= tablet ? 32 : 20);
}

/// Centra el contenido con un ancho máximo y márgenes laterales adaptados.
class MarcoPagina extends StatelessWidget {
  const MarcoPagina({super.key, required this.child, this.max = Bp.contenidoMax, this.sinMargen = false});
  final Widget child;
  final double max;
  final bool sinMargen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => Align(
      alignment: Alignment.topCenter,
      // Ajusta el alto al contenido: sin esto, en una barra inferior ocuparía toda la pantalla.
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: max),
        child: Padding(
          padding: sinMargen ? EdgeInsets.zero : EdgeInsets.symmetric(horizontal: Bp.margen(c.maxWidth)),
          child: child,
        ),
      ),
    ),
  );
}
