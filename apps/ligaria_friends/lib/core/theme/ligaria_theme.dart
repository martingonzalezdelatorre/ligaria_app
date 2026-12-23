import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../routing/transicion.dart';
import '../utils/responsive.dart';
import 'paleta.dart';
import 'tipo.dart';

/// Radio de esquina general (estilo app).
const double radioEditorial = 16;

/// Sombra suave de las tarjetas.
const List<BoxShadow> sombraTarjeta = [
  BoxShadow(color: Color(0x14102A20), blurRadius: 16, offset: Offset(0, 4)),
];

/// Tema Material 3 adaptado a la identidad editorial. Sin sombras, sin degradados.
abstract final class LigariaTheme {
  static const _forma = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(radioEditorial)),
  );
  static const _lineaFina = BorderSide(color: Paleta.linea);

  /// Tema de las pantallas según el tamaño de la ventana.
  static ThemeData para(BuildContext context) => Bp.esTablet(context) ? ancho : movil;

  /// En tablet y ordenador los avisos no cruzan toda la ventana.
  static ThemeData get ancho =>
      movil.copyWith(snackBarTheme: movil.snackBarTheme.copyWith(width: 520));

  /// Fondo blanco, igual en todos los tamaños.
  static ThemeData get movil {
    final base = claro;
    return base.copyWith(
      scaffoldBackgroundColor: Paleta.blanco,
      canvasColor: Paleta.blanco,
      appBarTheme: base.appBarTheme.copyWith(backgroundColor: Paleta.blanco),
      dialogTheme: base.dialogTheme.copyWith(backgroundColor: Paleta.blanco),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: Paleta.blanco,
        modalBackgroundColor: Paleta.blanco,
      ),
    );
  }

  static ThemeData get claro {
    final cs = const ColorScheme.light(
      primary: Paleta.verde,
      onPrimary: Paleta.crema,
      secondary: Paleta.verdeSecundario,
      onSecondary: Paleta.blanco,
      tertiary: Paleta.terracota,
      onTertiary: Paleta.blanco,
      error: Paleta.terracota,
      onError: Paleta.blanco,
      surface: Paleta.crema,
      onSurface: Paleta.verde,
      onSurfaceVariant: Paleta.grisTexto,
      outline: Paleta.linea,
      outlineVariant: Paleta.linea,
      surfaceContainerLowest: Paleta.blanco,
      surfaceContainerLow: Paleta.crema,
      surfaceContainer: Paleta.crema,
      surfaceContainerHigh: Paleta.blanco,
      surfaceContainerHighest: Paleta.blanco,
    );
    final texto = const TextTheme(
      displayLarge: TextStyle(fontFamily: Tipo.sans, fontSize: 56, height: 1.05),
      displayMedium: TextStyle(fontFamily: Tipo.sans, fontSize: 44, height: 1.06),
      displaySmall: TextStyle(fontFamily: Tipo.sans, fontSize: 36, height: 1.08),
      headlineLarge: TextStyle(fontFamily: Tipo.sans, fontSize: 32, height: 1.1),
      headlineMedium: TextStyle(fontFamily: Tipo.sans, fontSize: 28, height: 1.1),
      headlineSmall: TextStyle(fontFamily: Tipo.sans, fontSize: 24, height: 1.15),
      titleLarge: TextStyle(fontFamily: Tipo.sans, fontSize: 20, fontWeight: FontWeight.w600),
      titleMedium: TextStyle(fontFamily: Tipo.sans, fontSize: 16, fontWeight: FontWeight.w600),
      titleSmall: TextStyle(fontFamily: Tipo.sans, fontSize: 14, fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(fontFamily: Tipo.sans, fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontFamily: Tipo.sans, fontSize: 15, height: 1.5),
      bodySmall: TextStyle(fontFamily: Tipo.sans, fontSize: 13, height: 1.4),
      labelLarge: Tipo.boton,
      labelMedium: TextStyle(fontFamily: Tipo.sans, fontSize: 12, fontWeight: FontWeight.w500),
      labelSmall: TextStyle(fontFamily: Tipo.sans, fontSize: 11, fontWeight: FontWeight.w500),
    ).apply(bodyColor: Paleta.verde, displayColor: Paleta.verde);

    OutlineInputBorder campo(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radioEditorial),
      borderSide: BorderSide(color: c, width: w),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      fontFamily: Tipo.sans,
      textTheme: texto,
      scaffoldBackgroundColor: Paleta.crema,
      canvasColor: Paleta.crema,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Paleta.verde.withValues(alpha: .04),
      dividerTheme: const DividerThemeData(color: Paleta.linea, thickness: 1, space: 1),
      pageTransitionsTheme: TransicionLigaria.tema,
      appBarTheme: const AppBarTheme(
        backgroundColor: Paleta.crema,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Paleta.verde,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Paleta.blanco,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: Tipo.secundario.copyWith(fontSize: 14),
        border: campo(Paleta.linea),
        enabledBorder: campo(Paleta.linea),
        focusedBorder: campo(Paleta.verde, 1.2),
        errorBorder: campo(Paleta.terracota),
        focusedErrorBorder: campo(Paleta.terracota, 1.2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Paleta.verde,
          foregroundColor: Paleta.crema,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: _forma,
          textStyle: Tipo.boton,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Paleta.verde,
          side: const BorderSide(color: Paleta.verde),
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: _forma,
          textStyle: Tipo.boton,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Paleta.verde,
          shape: _forma,
          textStyle: Tipo.boton,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Paleta.crema,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Paleta.crema,
        elevation: 0,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          side: _lineaFina,
        ),
        constraints: BoxConstraints(maxWidth: 640),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Paleta.crema,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(radioEditorial)),
          side: _lineaFina,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Paleta.verde,
        contentTextStyle: TextStyle(fontFamily: Tipo.sans, fontSize: 14, color: Paleta.crema),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: _forma,
        actionTextColor: Paleta.crema,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 2,
        activeTrackColor: Paleta.verde,
        inactiveTrackColor: Paleta.linea,
        thumbColor: Paleta.verde,
        overlayColor: Paleta.verde.withValues(alpha: .08),
        rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 7, elevation: 0, pressedElevation: 0),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7, elevation: 0, pressedElevation: 0),
        valueIndicatorColor: Paleta.verde,
        valueIndicatorTextStyle: const TextStyle(color: Paleta.crema, fontFamily: Tipo.sans),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Paleta.crema : Paleta.grisTexto,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Paleta.verde : Paleta.linea,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: Paleta.verde, linearTrackColor: Paleta.linea),
    );
  }
}
