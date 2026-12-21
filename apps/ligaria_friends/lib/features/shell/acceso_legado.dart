import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

/// Puente con las funciones que ya existían antes del rediseño (ligas y grupos, Store, ranking,
/// estadísticas, ajustes, mensajes y bandeja de avisos reales). El perfil editorial las ofrece
/// como entradas, de modo que ninguna funcionalidad se pierde. Cada callback abre la pantalla
/// existente con su tema original.
class AccesoLegado {
  const AccesoLegado({
    this.grupos,
    this.store,
    this.ranking,
    this.estadisticas,
    this.ajustes,
    this.mensajes,
    this.bandeja,
    this.salir,
    this.avisosSinLeer,
  });
  final void Function(BuildContext)? grupos,
      store,
      ranking,
      estadisticas,
      ajustes,
      mensajes,
      bandeja;
  final VoidCallback? salir;

  /// Contador de avisos reales (servicio de notificaciones); `null` en modo demo.
  final ValueListenable<int>? avisosSinLeer;
}
