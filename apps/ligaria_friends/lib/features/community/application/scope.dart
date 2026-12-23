import 'package:flutter/material.dart';
import '../../shell/acceso_legado.dart';
import 'comunidad_store.dart';

/// Expone el store, el acceso a funciones heredadas y la navegación por pestañas a todo el
/// subárbol. Las rutas empujadas con `Rutas.abrir` lo reinyectan.
class ComunidadScope extends InheritedNotifier<ComunidadStore> {
  const ComunidadScope({
    super.key,
    required ComunidadStore store,
    required this.legado,
    required this.cambiarPestana,
    this.pestana = 0,
    required super.child,
  }) : super(notifier: store);

  final AccesoLegado legado;
  final void Function(int) cambiarPestana;

  /// Pestaña abierta (la marca el menú lateral).
  final int pestana;

  @override
  bool updateShouldNotify(ComunidadScope oldWidget) =>
      super.updateShouldNotify(oldWidget) || oldWidget.pestana != pestana;

  static ComunidadScope of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<ComunidadScope>();
    assert(s != null, 'Falta ComunidadScope sobre este contexto');
    return s!;
  }

  /// Lectura sin suscribirse a cambios (para callbacks).
  static ComunidadScope leer(BuildContext context) {
    final s = context.getInheritedWidgetOfExactType<ComunidadScope>();
    assert(s != null, 'Falta ComunidadScope sobre este contexto');
    return s!;
  }

  ComunidadStore get store => notifier!;
}

extension ComunidadContexto on BuildContext {
  /// Store escuchando cambios: reconstruye el widget cuando cambia.
  ComunidadStore get comunidad => ComunidadScope.of(this).store;

  /// Store sin suscripción (acciones desde callbacks).
  ComunidadStore get comunidadAccion => ComunidadScope.leer(this).store;

  AccesoLegado get legado => ComunidadScope.leer(this).legado;

  /// Vuelve a la raíz y cambia de pestaña.
  void irAPestana(int i) {
    final s = ComunidadScope.leer(this);
    Navigator.of(this).popUntil((r) => r.isFirst);
    s.cambiarPestana(i);
  }
}
