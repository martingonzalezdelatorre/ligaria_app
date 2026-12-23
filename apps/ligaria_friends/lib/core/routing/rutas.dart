import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../features/community/application/scope.dart';
import '../../features/shell/marco_escritorio.dart';
import '../theme/ligaria_theme.dart';
import 'transicion.dart';

/// Navegación de las pantallas editoriales. Cada ruta empujada recibe el tema editorial y el
/// scope (store + acceso heredado) del contexto que la abre, porque el `Navigator` está por
/// encima de ambos. En tablet y ordenador conserva el menú lateral.
abstract final class Rutas {
  static bool _desdeMenu = false;

  static Future<R?> abrir<R>(BuildContext context, Widget pagina, {Destino? destino}) =>
      _empujar<R>(context, _ruta<R>(context, pagina, destino));

  /// Sustituye la pantalla actual (p. ej. el asistente por el detalle del partido creado).
  static Future<R?> reemplazar<R>(BuildContext context, Widget pagina, {Destino? destino}) =>
      Navigator.of(context).pushReplacement<R, void>(_ruta<R>(context, pagina, destino));

  /// Abre una pantalla anterior al rediseño: conserva su tema y le añade el menú lateral.
  static Future<void> abrirAnterior(BuildContext context, Widget pagina, {required Destino destino}) {
    final scope = ComunidadScope.leer(context);
    return _empujar<void>(
      context,
      RutaConMenu(
        builder: (_) => _conScope(
          scope,
          MarcoEscritorio(destino: destino, ajustarAncho: true, child: Aparicion(child: pagina)),
        ),
      ),
    );
  }

  /// Lo que abra [f] sustituye a las pantallas abiertas sobre la raíz, en un solo cambio: así no
  /// se ve de paso la pantalla de debajo.
  static void desdeMenu(BuildContext context, void Function(BuildContext) f) {
    _desdeMenu = true;
    try {
      f(context);
    } finally {
      _desdeMenu = false;
    }
  }

  static Future<R?> _empujar<R>(BuildContext context, Route<R> ruta) {
    final n = Navigator.of(context);
    return _desdeMenu ? n.pushAndRemoveUntil<R>(ruta, (r) => r.isFirst) : n.push<R>(ruta);
  }

  // El scope se lee al abrir y no al construir: la pantalla de origen puede haberse cerrado ya.
  static Widget _conScope(ComunidadScope scope, Widget child) => ComunidadScope(
    store: scope.store,
    legado: scope.legado,
    cambiarPestana: scope.cambiarPestana,
    pestana: scope.pestana,
    child: child,
  );

  static Route<R> _ruta<R>(BuildContext context, Widget pagina, Destino? destino) {
    final scope = ComunidadScope.leer(context);
    return RutaConMenu<R>(
      builder: (_) => _conScope(
        scope,
        Builder(
          builder: (c) => Theme(
            data: LigariaTheme.para(c),
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark,
              child: MarcoEscritorio(destino: destino, child: Aparicion(child: pagina)),
            ),
          ),
        ),
      ),
    );
  }
}
