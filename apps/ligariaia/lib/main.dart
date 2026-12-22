import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'core/idioma.dart';
import 'core/theme_mode.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/api.dart';
import 'core/auth.dart';
import 'core/notificaciones.dart';
import 'core/router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Pantalla de carga inmediata mientras se recupera la sesión guardada.
  runApp(const AppCargaInicial(nombre: 'Ligaria IA', paleta: PaletaClara.azul));
  final api = ApiClient();
  await api.cargar();
  // Si venimos del enlace de «recuperar contraseña» (?email=…&token=…), lo recordamos.
  final q = Uri.base.queryParameters;
  if (q['email'] != null && q['token'] != null) {
    enlaceRecuperacion = (email: q['email']!, token: q['token']!);
    recuperacionInicial = true;
  }
  runApp(
    ProviderScope(
      overrides: [apiProvider.overrideWithValue(api)],
      child: const LigariaApp(),
    ),
  );
}

final _locales = [for (final (l, _) in idiomasApp) l];
const _delegates = [
  AppL10n.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

class LigariaApp extends ConsumerWidget {
  const LigariaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Ligaria',
      debugShowCheckedModeBanner: false,
      theme: temaClaro(paleta: PaletaClara.azul),
      darkTheme: temaOscuro(),
      themeMode: ref.watch(themeModeProvider),
      locale: ref.watch(idiomaProvider),
      supportedLocales: _locales,
      localizationsDelegates: _delegates,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) =>
          NotificacionesRaiz(child: child ?? const SizedBox.shrink()),
    );
  }
}
