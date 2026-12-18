import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/api.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/categoria_edad.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/features/escuela/equipos_tab.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

Future<void> _abrir(WidgetTester tester, List<EquipoLite> equipos) async {
  final repo = MockRepo();
  when(() => repo.equipos('esc1')).thenAnswer((_) async => equipos);
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [ligaRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(
        localizationsDelegates: [
          AppL10n.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppL10n.supportedLocales,
        locale: Locale('es'),
        home: EquiposTab(escuelaId: 'esc1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const equipos = [
    EquipoLite(
      id: 'a',
      nombre: 'Águilas',
      deporteId: 'tenis',
      categoria: CategoriaEquipo.alevin,
    ),
    EquipoLite(
      id: 'b',
      nombre: 'Halcones',
      deporteId: 'tenis',
      categoria: CategoriaEquipo.infantil,
    ),
    EquipoLite(id: 'c', nombre: 'Veteranos del club', deporteId: 'padel'),
  ];

  testWidgets('el listado de equipos usa tarjetas con buscador y filtro', (
    tester,
  ) async {
    await _abrir(tester, equipos);
    expect(find.byType(Card), findsNWidgets(3));
    expect(find.byKey(const Key('buscar-equipo')), findsOneWidget);
    expect(find.text('Todos (3)'), findsOneWidget);
    expect(find.text('Alevín (1)'), findsOneWidget);
    expect(find.text('Sin categoría (1)'), findsOneWidget);
  });

  testWidgets('buscar ignora mayúsculas y tildes', (tester) async {
    await _abrir(tester, equipos);
    await tester.enterText(find.byKey(const Key('buscar-equipo')), 'aguilas');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('equipo-a')), findsOneWidget);
    expect(find.byKey(const Key('equipo-b')), findsNothing);

    await tester.enterText(find.byKey(const Key('buscar-equipo')), 'zzz');
    await tester.pumpAndSettle();
    expect(
      find.text('Ningún equipo coincide con la búsqueda.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'el filtro por categoría deja solo los equipos de esa categoría',
    (tester) async {
      await _abrir(tester, equipos);
      await tester.tap(find.byKey(const Key('filtro-equipo-INFANTIL')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('equipo-b')), findsOneWidget);
      expect(find.byKey(const Key('equipo-a')), findsNothing);
      expect(find.byKey(const Key('equipo-c')), findsNothing);

      await tester.tap(find.byKey(const Key('filtro-equipo-')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('equipo-c')), findsOneWidget);
    },
  );

  testWidgets('con más de diez equipos se pagina', (tester) async {
    await _abrir(tester, [
      for (var i = 0; i < 12; i++)
        EquipoLite(id: 'e$i', nombre: 'Equipo $i', deporteId: 'tenis'),
    ]);
    expect(find.byType(Card), findsNWidgets(10));
    await tester.tap(find.byKey(const Key('pagina-siguiente')));
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNWidgets(2));
    expect(find.text('Página 2 de 2'), findsOneWidget);
  });
}
