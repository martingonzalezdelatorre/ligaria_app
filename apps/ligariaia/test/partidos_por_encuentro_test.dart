import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/features/organizador/ligas_tab.dart';

void main() {
  ParamsCalendario? params;

  Future<void> abrir(
    WidgetTester tester, {
    bool padel = false,
    String formato = 'LIGA',
  }) async {
    params = null;
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        locale: const Locale('es'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => params = await showDialog<ParamsCalendario>(
              context: context,
              builder: (_) => Dialog(
                child: GenerarCalendarioDialog(padel: padel, formato: formato),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> generar(WidgetTester tester) async {
    await tester.tap(find.text('Generar'));
    await tester.pumpAndSettle();
  }

  const individuales = Key('generar-individuales');
  const dobles = Key('generar-dobles');

  testWidgets('tenis: la organización fija individuales y dobles', (
    tester,
  ) async {
    await abrir(tester);
    await tester.enterText(find.byKey(individuales), '4');
    await tester.enterText(find.byKey(dobles), '2');
    await generar(tester);
    expect(params!.partidos, (individuales: 4, dobles: 2));
  });

  testWidgets('pádel: solo se piden dobles', (tester) async {
    await abrir(tester, padel: true);
    expect(find.byKey(individuales), findsNothing);
    await tester.enterText(find.byKey(dobles), '5');
    await generar(tester);
    expect(params!.partidos, (individuales: 0, dobles: 5));
  });

  testWidgets('hace falta al menos un partido', (tester) async {
    await abrir(tester, padel: true);
    await tester.enterText(find.byKey(dobles), '0');
    await generar(tester);
    expect(params, isNull);
    expect(
      find.text('Indica al menos un partido por encuentro.'),
      findsOneWidget,
    );
  });

  testWidgets('en eliminatoria el total debe ser impar', (tester) async {
    await abrir(tester, padel: true, formato: 'ELIMINATORIA');
    await tester.enterText(find.byKey(dobles), '2');
    await generar(tester);
    expect(params, isNull);
    expect(find.textContaining('debe ser impar'), findsOneWidget);
  });
}
