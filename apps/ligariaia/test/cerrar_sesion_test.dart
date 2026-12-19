import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligariaia/core/api.dart';
import 'package:ligariaia/core/router.dart';
import 'package:ligariaia/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// JWT mínimo (sin firma real) que la app acepta como sesión vigente.
String _jwt() {
  String b(Map<String, Object?> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
  return '${b({'alg': 'none'})}.${b({'sub': 'u1', 'email': 'ana@x.es', 'exp': exp})}.x';
}

void main() {
  testWidgets('con la API real, «Cerrar sesión» en Mi cuenta devuelve al login y borra el token', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiClient(
      cliente: MockClient((http.Request r) async => http.Response('[]', 200, headers: {'content-type': 'application/json'})),
      baseUrl: 'http://api.test',
    );
    await api.fijarToken(_jwt());
    expect(api.haySesion, isTrue);

    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final contenedor = ProviderContainer(overrides: [apiProvider.overrideWithValue(api)]);
    addTearDown(contenedor.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: contenedor,
        child: Consumer(
          builder: (_, ref, _) => MaterialApp.router(
            routerConfig: ref.watch(routerProvider),
            localizationsDelegates: AppL10n.localizationsDelegates,
            supportedLocales: AppL10n.supportedLocales,
            locale: const Locale('es'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final router = contenedor.read(routerProvider);
    router.go('/cuenta');
    await tester.pumpAndSettle();

    final salir = find.text('Cerrar sesión');
    await tester.scrollUntilVisible(salir, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(salir);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(api.haySesion, isFalse);
    expect((await SharedPreferences.getInstance()).getString('ligaria_token'), isNull);
    expect(find.byKey(const Key('login-registro')), findsOneWidget); // estamos en el login
  });
}
