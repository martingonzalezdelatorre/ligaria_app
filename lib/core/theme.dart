import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Anchos de referencia para el diseño adaptable.
class Pantalla {
  static const double compacta = 600;
  static const double media = 900;
  static const double contenidoMax = 1100;
  static bool esAncha(BuildContext c) => MediaQuery.sizeOf(c).width >= media;
}

/// Paleta: claro y limpio. Verde pista como único color de marca; el resto, neutros.
const tinta = Color(0xFF14201B); // texto principal
const verdeMarca = Color(0xFF0B7A5A); // acción principal
const verdeMarcaOscuro = Color(0xFF085C44);
const verdeSuave = Color(0xFFE5F3ED); // fondos de énfasis suave
const fondoApp = Color(0xFFF6F7F6); // fondo de pantalla
const superficieClara = Colors.white; // tarjetas
const bordeSuave = Color(0xFFE4E8E6);
const textoSecundario = Color(0xFF5B6B64);
const _acento = Color(0xFFE8A317); // ámbar: destacados puntuales

ThemeData _construir(Brightness brillo) {
  final claro = brillo == Brightness.light;
  final cs = claro
      ? ColorScheme.fromSeed(
          seedColor: verdeMarca,
          brightness: Brightness.light,
        ).copyWith(
          primary: verdeMarca,
          onPrimary: Colors.white,
          primaryContainer: verdeSuave,
          onPrimaryContainer: verdeMarcaOscuro,
          secondary: const Color(0xFF3D5A80),
          onSecondary: Colors.white,
          tertiary: _acento,
          onTertiary: tinta,
          surface: fondoApp,
          onSurface: tinta,
          onSurfaceVariant: textoSecundario,
          outline: const Color(0xFFB9C4BF),
          outlineVariant: bordeSuave,
          surfaceContainerLowest: superficieClara,
          surfaceContainerLow: const Color(0xFFFAFBFA),
          surfaceContainer: const Color(0xFFF0F3F1),
          surfaceContainerHigh: const Color(0xFFEAEEEC),
          surfaceContainerHighest: const Color(0xFFE3E8E6),
        )
      : ColorScheme.fromSeed(
          seedColor: verdeMarca,
          brightness: Brightness.dark,
        ).copyWith(
          primary: const Color(0xFF4FD1A5),
          onPrimary: const Color(0xFF00291D),
          surface: const Color(0xFF111715),
          surfaceContainerLowest: const Color(0xFF0D1311),
          surfaceContainerLow: const Color(0xFF161D1A),
          surfaceContainer: const Color(0xFF1A2220),
          surfaceContainerHigh: const Color(0xFF1F2825),
          surfaceContainerHighest: const Color(0xFF26302D),
          outlineVariant: const Color(0xFF2B3632),
        );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    brightness: brillo,
  );
  final t = base.textTheme.apply(
    bodyColor: cs.onSurface,
    displayColor: cs.onSurface,
  );
  final tt = t.copyWith(
    displaySmall: t.displaySmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -1,
    ),
    headlineMedium: t.headlineMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -.6,
    ),
    headlineSmall: t.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
    ),
    titleLarge: t.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -.2,
    ),
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
  final borde = cs.outlineVariant;
  final fondo = cs.surface;
  final tarjeta = claro ? superficieClara : cs.surfaceContainer;
  RoundedRectangleBorder redondo(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder campo(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c, width: w),
  );

  return base.copyWith(
    scaffoldBackgroundColor: fondo,
    textTheme: tt,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    appBarTheme: AppBarTheme(
      backgroundColor: tarjeta,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: borde)),
      titleTextStyle: tt.titleLarge?.copyWith(color: cs.onSurface),
    ),
    cardTheme: CardThemeData(
      color: tarjeta,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borde),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    iconTheme: IconThemeData(color: cs.onSurface),
    tabBarTheme: TabBarThemeData(
      dividerColor: borde,
      indicatorSize: TabBarIndicatorSize.label,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: cs.primary, width: 3),
        borderRadius: BorderRadius.circular(3),
      ),
      labelColor: cs.primary,
      unselectedLabelColor: cs.onSurfaceVariant,
      labelStyle: tt.labelLarge,
      unselectedLabelStyle: tt.labelLarge,
      labelPadding: const EdgeInsets.symmetric(horizontal: 16),
      overlayColor: WidgetStatePropertyAll(cs.primary.withValues(alpha: .06)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: claro ? superficieClara : cs.surfaceContainerHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: campo(cs.outline.withValues(alpha: .6)),
      enabledBorder: campo(cs.outline.withValues(alpha: .6)),
      focusedBorder: campo(cs.primary, 2),
      errorBorder: campo(cs.error),
      focusedErrorBorder: campo(cs.error, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: redondo(12),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        minimumSize: const Size(64, 48),
        shape: redondo(12),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.onSurface,
        side: BorderSide(color: cs.outline),
        minimumSize: const Size(64, 48),
        shape: redondo(12),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: cs.primary,
        shape: redondo(10),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.primary,
      foregroundColor: cs.onPrimary,
      elevation: 2,
      shape: redondo(16),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: borde),
      backgroundColor: claro ? superficieClara : cs.surfaceContainerHigh,
      selectedColor: cs.primaryContainer,
      labelStyle: TextStyle(
        color: cs.onSurface,
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: redondo(12),
      iconColor: cs.onSurfaceVariant,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tarjeta,
      surfaceTintColor: Colors.transparent,
      shape: redondo(20),
      constraints: const BoxConstraints(minWidth: 400, maxWidth: 560),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      titleTextStyle: tt.titleLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tarjeta,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: tinta,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w500,
      ),
      shape: redondo(12),
      insetPadding: const EdgeInsets.all(12),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: tarjeta,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: cs.primaryContainer,
      height: 66,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? cs.primary
              : cs.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected)
              ? cs.primary
              : cs.onSurfaceVariant,
        ),
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: tarjeta,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: cs.primary),
    dividerTheme: DividerThemeData(color: borde, space: 1, thickness: 1),
    extensions: [Marca(acento: _acento, borde: borde, superficie: tarjeta)],
  );
}

/// Colores de marca adicionales: `Marca.de(context)`.
class Marca extends ThemeExtension<Marca> {
  const Marca({
    required this.acento,
    required this.borde,
    required this.superficie,
  });
  final Color acento, borde, superficie;
  static Marca de(BuildContext c) =>
      Theme.of(c).extension<Marca>() ??
      const Marca(
        acento: _acento,
        borde: bordeSuave,
        superficie: superficieClara,
      );
  @override
  Marca copyWith({Color? acento, Color? borde, Color? superficie}) => Marca(
    acento: acento ?? this.acento,
    borde: borde ?? this.borde,
    superficie: superficie ?? this.superficie,
  );
  @override
  Marca lerp(Marca? other, double t) => other == null
      ? this
      : Marca(
          acento: Color.lerp(acento, other.acento, t)!,
          borde: Color.lerp(borde, other.borde, t)!,
          superficie: Color.lerp(superficie, other.superficie, t)!,
        );
}

ThemeData temaClaro() => _construir(Brightness.light);
ThemeData temaOscuro() => _construir(Brightness.dark);

/// Modo de tema (sistema / claro / oscuro), persistido localmente. Por defecto, claro.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _clave = 'theme_mode';

  @override
  ThemeMode build() {
    _cargar();
    return ThemeMode.light;
  }

  Future<void> _cargar() async {
    try {
      final v = (await SharedPreferences.getInstance()).getString(_clave);
      final m = ThemeMode.values.where((x) => x.name == v).firstOrNull;
      if (m != null) state = m;
    } catch (_) {}
  }

  Future<void> set(ThemeMode modo) async {
    state = modo;
    try {
      await (await SharedPreferences.getInstance()).setString(
        _clave,
        modo.name,
      );
    } catch (_) {}
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
