import 'package:flutter/material.dart';
import 'paleta.dart';

/// Estilos tipográficos: serif editorial (DM Serif Display) para títulos e Inter para el texto.
abstract final class Tipo {
  static const serif = 'DMSerifDisplay';
  static const sans = 'Inter';

  /// Título serif de cualquier tamaño.
  /// Títulos en Inter en negrita (estilo app). El tamaño de diseño se reduce un poco porque la
  /// sans es más ancha que la serif original. [cursiva] se conserva por compatibilidad y no se usa.
  static TextStyle titulo(double size, {Color color = Paleta.verde, bool cursiva = false}) {
    final s = size >= 36 ? size * .78 : (size >= 24 ? size * .88 : size * .92);
    return TextStyle(
      fontFamily: sans,
      fontSize: s,
      height: 1.15,
      letterSpacing: s > 28 ? -0.9 : -0.3,
      color: color,
      fontWeight: s >= 28 ? FontWeight.w800 : FontWeight.w700,
    );
  }

  /// Sobretítulo en versalitas con tracking (se escribe en mayúsculas en el widget).
  static const sobretitulo = TextStyle(
    fontFamily: sans,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.5,
    height: 1.2,
    color: Paleta.grisTexto,
  );

  static const cuerpo = TextStyle(
    fontFamily: sans,
    fontSize: 15,
    height: 1.5,
    fontWeight: FontWeight.w400,
    color: Paleta.verde,
  );

  static const cuerpoMedio = TextStyle(
    fontFamily: sans,
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: Paleta.verde,
  );

  static const nombre = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w600,
    color: Paleta.verde,
  );

  static const secundario = TextStyle(
    fontFamily: sans,
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w400,
    color: Paleta.grisTexto,
  );

  static const boton = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
  );
}
