import 'package:flutter/material.dart';
import '../../features/community/application/scope.dart';
import '../theme/ligaria_theme.dart';

/// Navegación de las pantallas editoriales. Cada ruta empujada recibe el tema editorial y el
/// scope (store + acceso heredado) del contexto que la abre, porque el `Navigator` está por
/// encima de ambos.
abstract final class Rutas {
  static Future<R?> abrir<R>(BuildContext context, Widget pagina) =>
      Navigator.of(context).push<R>(_ruta<R>(context, pagina));

  /// Sustituye la pantalla actual (p. ej. el asistente por el detalle del partido creado).
  static Future<R?> reemplazar<R>(BuildContext context, Widget pagina) =>
      Navigator.of(context).pushReplacement<R, void>(_ruta<R>(context, pagina));

  static Route<R> _ruta<R>(BuildContext context, Widget pagina) {
    final scope = ComunidadScope.leer(context);
    return PageRouteBuilder<R>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => ComunidadScope(
          store: scope.store,
          legado: scope.legado,
          cambiarPestana: scope.cambiarPestana,
          child: Theme(data: LigariaTheme.claro, child: pagina),
        ),
        transitionsBuilder: (_, a, _, child) {
          final curva = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curva,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(curva),
              child: child,
            ),
          );
        },
    );
  }
}
