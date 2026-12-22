import 'package:flutter/material.dart';

const acentoNaranja = Color(0xFFFF8A3D); // naranja

/// Anchos de referencia para el diseño adaptable.
class Pantalla {
  static const double compacta = 600;
  static const double media = 900;
  static const double contenidoMax = 1100;
  static bool esAncha(BuildContext c) => MediaQuery.sizeOf(c).width >= media;
}

/// Paleta "punch" (compartida con Socio+).
const tinta = Color(0xFF06110E);

/// Alias para usar [tinta] dentro de [PaletaClara], donde el campo homónimo la oculta.
const negroTinta = tinta;
const lima = Color(0xFFC6FF3D);
const menta = Color(0xFF14C79A);
const verdeMarca = Color(0xFF0E7C66);
const cristal = Color(0x0FFFFFFF); // blanco 6 %
const bordeCristal = Color(0x1FFFFFFF); // blanco 12 %
const superficieOscura = Color(0xFF101D19);

/// Tema único, oscuro, con lima eléctrico como color principal.
ThemeData _construir(Brightness _, Color acento) {
  final cs = ColorScheme.fromSeed(seedColor: lima, brightness: Brightness.dark)
      .copyWith(
        primary: lima,
        onPrimary: tinta,
        primaryContainer: const Color(0xFF2B3F10),
        onPrimaryContainer: lima,
        secondary: menta,
        onSecondary: tinta,
        tertiary: acento,
        onTertiary: tinta,
        surface: tinta,
        onSurface: Colors.white,
        onSurfaceVariant: const Color(0xFFD3E0DA),
        outline: const Color(0xFF3F524A),
        outlineVariant: const Color(0xFF26372F),
        surfaceContainerLowest: tinta,
        surfaceContainerLow: const Color(0xFF0C1814),
        surfaceContainer: superficieOscura,
        surfaceContainerHigh: const Color(0xFF16261F),
        surfaceContainerHighest: const Color(0xFF1C2F27),
      );

  final base = ThemeData(useMaterial3: true, colorScheme: cs);
  final t = base.textTheme.apply(
    bodyColor: Colors.white,
    displayColor: Colors.white,
  );
  final tt = t.copyWith(
    displaySmall: t.displaySmall?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -1.5,
    ),
    headlineMedium: t.headlineMedium?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -1,
    ),
    headlineSmall: t.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -.8,
    ),
    titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );
  const borde = bordeCristal;
  RoundedRectangleBorder redondo(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder campo(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );

  return base.copyWith(
    scaffoldBackgroundColor: tinta,
    textTheme: tt,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: tt.titleLarge?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -.5,
        color: Colors.white,
      ),
    ),
    cardTheme: CardThemeData(
      color: cristal,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: borde),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    iconTheme: const IconThemeData(color: Colors.white),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(
        color: lima,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(color: lima.withValues(alpha: .35), blurRadius: 12),
        ],
      ),
      labelColor: tinta,
      unselectedLabelColor: Colors.white70,
      labelStyle: tt.labelLarge,
      splashBorderRadius: BorderRadius.circular(999),
      labelPadding: const EdgeInsets.symmetric(horizontal: 18),
      overlayColor: WidgetStatePropertyAll(lima.withValues(alpha: .08)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cristal,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: campo(borde),
      enabledBorder: campo(borde),
      focusedBorder: campo(lima, 1.5),
      errorBorder: campo(cs.error),
      focusedErrorBorder: campo(cs.error, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: lima,
        foregroundColor: tinta,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: redondo(16),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: lima,
        foregroundColor: tinta,
        minimumSize: const Size(64, 48),
        shape: redondo(16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: lima,
        side: BorderSide(color: lima.withValues(alpha: .6)),
        minimumSize: const Size(64, 48),
        shape: redondo(16),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: lima, shape: redondo(12)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: lima,
      foregroundColor: tinta,
      shape: redondo(16),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: lima.withValues(alpha: .4)),
      backgroundColor: lima.withValues(alpha: .12),
      labelStyle: const TextStyle(
        color: lima,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
    listTileTheme: ListTileThemeData(shape: redondo(16), iconColor: lima),
    dialogTheme: DialogThemeData(
      backgroundColor: superficieOscura,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: borde),
      ),
      constraints: const BoxConstraints(minWidth: 400, maxWidth: 560),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      titleTextStyle: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: superficieOscura,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: lima,
      contentTextStyle: const TextStyle(
        color: tinta,
        fontWeight: FontWeight.w700,
      ),
      shape: redondo(16),
      insetPadding: const EdgeInsets.all(12),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: tinta.withValues(alpha: .85),
      surfaceTintColor: Colors.transparent,
      indicatorColor: lima,
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? tinta : Colors.white70,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: s.contains(WidgetState.selected) ? lima : Colors.white70,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: tinta.withValues(alpha: .6),
      indicatorColor: lima,
      selectedIconTheme: const IconThemeData(color: tinta),
      unselectedIconTheme: const IconThemeData(color: Colors.white70),
      selectedLabelTextStyle: const TextStyle(
        fontWeight: FontWeight.w800,
        color: lima,
      ),
      unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: superficieOscura,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: lima),
    dividerTheme: const DividerThemeData(color: borde, space: 1, thickness: 1),
    extensions: [Marca(acento: acento, borde: borde, superficie: cristal)],
  );
}

/// Colores del modo claro de cada app. [salvia] (verde) es la de Ligaria Friends y la de por defecto;
/// [azul] es la de Ligaria IA, a juego con la web de gestión de clubes.
class PaletaClara {
  const PaletaClara({
    required this.primario,
    required this.primarioFuerte,
    required this.primarioSuave,
    required this.acento,
    required this.acentoSuave,
    required this.sobreAcento,
    required this.logoFin,
    required this.secundario,
    required this.secundarioSuave,
    required this.sobreSecundarioSuave,
    required this.fondo,
    required this.tinta,
    required this.textoSecundario,
    required this.borde,
    required this.contorno,
    required this.superficieBaja,
    required this.superficieAlta,
    required this.superficieMasAlta,
    this.plana = false,
  });

  final Color primario, primarioFuerte, primarioSuave;

  /// Degradado de logo y tarjeta destacada, y el color del texto que va encima.
  final Color acento, acentoSuave, sobreAcento, logoFin;
  final Color secundario, secundarioSuave, sobreSecundarioSuave;
  final Color fondo, tinta, textoSecundario, borde, contorno;
  final Color superficieBaja, superficieAlta, superficieMasAlta;

  /// Interfaz plana: fondo liso, pestañas subrayadas y sin brillos ni degradados.
  final bool plana;

  static const salvia = PaletaClara(
    primario: primarioClaro,
    primarioFuerte: primarioClaro,
    primarioSuave: Color(0xFFDCEBE4),
    acento: acentoClaro,
    acentoSuave: acentoClaroSuave,
    sobreAcento: negroTinta,
    logoFin: Color(0xFF3FAF7E),
    secundario: Color(0xFF8A6D3B),
    secundarioSuave: arenaClaroSuave,
    sobreSecundarioSuave: Color(0xFF5C4317),
    fondo: fondoClaro,
    tinta: tintaClara,
    textoSecundario: textoSecundarioClaro,
    borde: bordeClaro,
    contorno: Color(0xFFC5CEC8),
    superficieBaja: Color(0xFFFAFBF9),
    superficieAlta: Color(0xFFEDF1EC),
    superficieMasAlta: Color(0xFFE5EBE6),
  );

  static const azul = PaletaClara(
    primario: Color(0xFF2563EB),
    primarioFuerte: Color(0xFF1E3A8A),
    primarioSuave: Color(0xFFEAF0FE),
    acento: Color(0xFF2563EB),
    acentoSuave: Color(0xFF1D4ED8),
    sobreAcento: Colors.white,
    logoFin: Color(0xFF1D4ED8),
    secundario: Color(0xFF3F4858),
    secundarioSuave: Color(0xFFF1F3F6),
    sobreSecundarioSuave: Color(0xFF111827),
    fondo: Color(0xFFF6F7F9),
    tinta: Color(0xFF111827),
    textoSecundario: Color(0xFF667085),
    borde: Color(0xFFE4E7EC),
    contorno: Color(0xFFC3C9D3),
    superficieBaja: Color(0xFFF9FAFB),
    superficieAlta: Color(0xFFF1F3F6),
    superficieMasAlta: Color(0xFFE9ECF1),
    plana: true,
  );

  static PaletaClara de(BuildContext c) => Marca.de(c).paleta;
}

/// Interfaz plana (solo en claro y con una paleta que lo pida).
bool esPlana(BuildContext c) =>
    Theme.of(c).brightness == Brightness.light && PaletaClara.de(c).plana;

/// Colores de marca adicionales: `Theme.of(context).extension<Marca>()!`.
class Marca extends ThemeExtension<Marca> {
  const Marca({
    required this.acento,
    required this.borde,
    required this.superficie,
    this.paleta = PaletaClara.salvia,
  });
  final Color acento, borde, superficie;
  final PaletaClara paleta;
  static Marca de(BuildContext c) =>
      Theme.of(c).extension<Marca>() ??
      const Marca(
        acento: acentoNaranja,
        borde: bordeCristal,
        superficie: cristal,
      );
  @override
  Marca copyWith({Color? acento, Color? borde, Color? superficie}) => Marca(
    acento: acento ?? this.acento,
    borde: borde ?? this.borde,
    superficie: superficie ?? this.superficie,
    paleta: paleta,
  );
  @override
  Marca lerp(Marca? other, double t) => other == null
      ? this
      : Marca(
          acento: Color.lerp(acento, other.acento, t)!,
          borde: Color.lerp(borde, other.borde, t)!,
          superficie: Color.lerp(superficie, other.superficie, t)!,
          paleta: t < .5 ? paleta : other.paleta,
        );
}

/// Paleta clara "Salvia": pensada para cansar poco la vista. Fondo gris-verdoso muy suave
/// (no blanco puro), texto gris pizarra (no negro) y un verde salvia poco saturado como principal.
/// La salvia clara es el acento (logo, tarjeta destacada, degradados) y la arena da el toque cálido.
/// En oscuro el acento sigue siendo la lima de siempre.
const acentoClaro = Color(0xFF86CFA6); // salvia clara
const acentoClaroSuave = Color(0xFFD5F0E0); // salvia muy pálida
const arenaClaro = Color(0xFFE9D3A8); // arena: toque cálido
const arenaClaroSuave = Color(0xFFF3E3C8);

/// Acento destacado según el modo: lima en oscuro, salvia clara en claro.
Color acentoDe(BuildContext c) => Theme.of(c).brightness == Brightness.light
    ? PaletaClara.de(c).acento
    : lima;

/// Texto e iconos sobre [acentoDe]: blanco en azul, tinta en salvia y en oscuro.
Color sobreAcentoDe(BuildContext c) =>
    Theme.of(c).brightness == Brightness.light
    ? PaletaClara.de(c).sobreAcento
    : tinta;

/// Segundo tono del degradado de acento: menta en oscuro, salvia muy pálida en claro.
Color acentoSuaveDe(BuildContext c) =>
    Theme.of(c).brightness == Brightness.light
    ? PaletaClara.de(c).acentoSuave
    : menta;

const primarioClaro = Color(
  0xFF0F5C42,
); // verde salvia: botones, pestañas, iconos activos
const fondoClaro = Color(0xFFF3F5F4);
const superficieClara = Color(0xFFFFFFFF);
const tintaClara = Color(0xFF14241E); // texto principal: gris pizarra, no negro
const textoSecundarioClaro = Color(0xFF6B7570);
const bordeClaro = Color(0xFFE4E8E6);

/// Fuente de las apps (Inter, empaquetada en este paquete).
const fuenteApp = 'packages/ligaria_ui/Inter';

ThemeData _construirClaro(Color acento, PaletaClara p) {
  final cs =
      ColorScheme.fromSeed(
        seedColor: p.primario,
        brightness: Brightness.light,
      ).copyWith(
        primary: p.primario,
        onPrimary: Colors.white,
        primaryContainer: p.primarioSuave,
        onPrimaryContainer: p.primario,
        secondary: p.secundario,
        onSecondary: Colors.white,
        secondaryContainer: p.secundarioSuave,
        onSecondaryContainer: p.sobreSecundarioSuave,
        tertiary: acento,
        onTertiary: p.tinta,
        surface: p.fondo,
        onSurface: p.tinta,
        onSurfaceVariant: p.textoSecundario,
        outline: p.contorno,
        outlineVariant: p.borde,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: p.superficieBaja,
        surfaceContainer: Colors.white,
        surfaceContainerHigh: p.superficieAlta,
        surfaceContainerHighest: p.superficieMasAlta,
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    fontFamily: fuenteApp,
  );
  final t = base.textTheme.apply(bodyColor: p.tinta, displayColor: p.tinta);
  final tt = t.copyWith(
    displaySmall: t.displaySmall?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -1.5,
    ),
    headlineMedium: t.headlineMedium?.copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -1,
    ),
    headlineSmall: t.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -.8,
    ),
    titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );
  final borde = p.borde;
  RoundedRectangleBorder redondo(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder campo(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );

  return base.copyWith(
    scaffoldBackgroundColor: p.fondo,
    textTheme: tt,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.tinta,
      iconTheme: IconThemeData(color: p.tinta),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: tt.titleLarge?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -.5,
        color: p.tinta,
      ),
    ),
    cardTheme: CardThemeData(
      color: superficieClara,
      surfaceTintColor: Colors.transparent,
      shadowColor: p.tinta.withValues(alpha: .18),
      elevation: p.plana ? 0 : 2,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: p.plana ? BorderSide(color: borde) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
    ),
    iconTheme: IconThemeData(color: p.tinta),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(
        color: p.plana ? p.primarioSuave : p.primario,
        borderRadius: BorderRadius.circular(999),
      ),
      labelColor: p.plana ? p.primario : Colors.white,
      unselectedLabelColor: cs.onSurfaceVariant,
      labelStyle: tt.labelLarge,
      splashBorderRadius: BorderRadius.circular(999),
      labelPadding: const EdgeInsets.symmetric(horizontal: 18),
      overlayColor: WidgetStatePropertyAll(p.primario.withValues(alpha: .08)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: campo(borde),
      enabledBorder: campo(borde),
      focusedBorder: campo(p.primario, 1.5),
      errorBorder: campo(cs.error),
      focusedErrorBorder: campo(cs.error, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primario,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: redondo(16),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.primario,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        shape: redondo(16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primario,
        side: BorderSide(color: p.primario.withValues(alpha: .5)),
        minimumSize: const Size(64, 48),
        shape: redondo(16),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primario,
        shape: redondo(12),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primario,
      foregroundColor: Colors.white,
      shape: redondo(16),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: p.primario.withValues(alpha: .25)),
      backgroundColor: p.primario.withValues(alpha: .08),
      labelStyle: TextStyle(
        color: p.primario,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
    listTileTheme: ListTileThemeData(shape: redondo(16), iconColor: p.primario),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: borde),
      ),
      constraints: const BoxConstraints(minWidth: 400, maxWidth: 560),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: p.tinta,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.tinta,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
      ),
      actionTextColor: p.plana ? const Color(0xFF93B4FF) : p.acento,
      shape: redondo(16),
      insetPadding: const EdgeInsets.all(12),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.primario.withValues(alpha: .12),
      height: 68,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? p.primario
              : cs.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: s.contains(WidgetState.selected)
              ? p.primario
              : cs.onSurfaceVariant,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.white.withValues(alpha: .7),
      indicatorColor: cs.primaryContainer,
      selectedIconTheme: IconThemeData(color: p.primario),
      unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        fontWeight: FontWeight.w800,
        color: p.primario,
      ),
      unselectedLabelTextStyle: TextStyle(color: cs.onSurfaceVariant),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primario),
    dividerTheme: DividerThemeData(color: borde, space: 1, thickness: 1),
    extensions: [
      Marca(
        acento: acento,
        borde: borde,
        superficie: superficieClara,
        paleta: p,
      ),
    ],
  );
}

/// [paleta] fija los colores del modo claro de cada app (Friends: salvia; Ligaria IA: azul).
/// [acento] diferencia cada app (ligariaia: naranja, friends: otro) sin cambiar la base.
///
/// `temaOscuro` es la estética original "punch" (tinta + lima); `temaClaro` la variante clara.
/// Para volver atrás basta con usar `ThemeMode.dark` (o la etiqueta git `tema-oscuro-lima-v1`).
ThemeData temaClaro({
  Color acento = acentoNaranja,
  PaletaClara paleta = PaletaClara.salvia,
}) => _construirClaro(acento, paleta);
ThemeData temaOscuro({Color acento = acentoNaranja}) =>
    _construir(Brightness.dark, acento);
