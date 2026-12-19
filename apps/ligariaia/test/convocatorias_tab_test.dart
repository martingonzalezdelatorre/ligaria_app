import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart' hide ResumenLiga;
import 'package:ligariaia/features/alumno/convocatorias_tab.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

Convocatoria conv(String jugador, String nombre, {bool? asiste}) => Convocatoria(
  encuentroId: 'E1',
  equipoId: 'A',
  equipo: 'Alevín',
  jugadorId: jugador,
  nombre: nombre,
  convocado: true,
  asiste: asiste,
  esMio: true,
  puedeResponder: true,
);

void main() {
  late MockRepo repo;
  setUp(() {
    repo = MockRepo();
    when(() => repo.misEquipos()).thenAnswer((_) async => const []);
    when(() => repo.misEntrenos()).thenAnswer((_) async => const []);
  });

  Widget envuelve() => ProviderScope(
    overrides: [ligaRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      locale: const Locale('es'),
      home: const Scaffold(body: ConvocatoriasTab()),
    ),
  );

  testWidgets('las pendientes van primero y se aprueban desde la pestaña', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1300, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => repo.convocatorias()).thenAnswer(
      (_) async => [conv('1', 'Leo'), conv('2', 'Eva', asiste: true)],
    );
    when(
      () => repo.responderConvocatoria('E1', '1', true),
    ).thenAnswer((_) async {});

    await tester.pumpWidget(envuelve());
    await tester.pumpAndSettle();
    expect(find.text('Pendientes de aprobar'), findsOneWidget);
    expect(find.text('Ya respondidas'), findsOneWidget);

    await tester.tap(find.byKey(const Key('conv-asiste-1-E1')));
    await tester.pumpAndSettle();
    verify(() => repo.responderConvocatoria('E1', '1', true)).called(1);
  });

  testWidgets('sin convocatorias se explica cuándo aparecerán', (tester) async {
    when(() => repo.convocatorias()).thenAnswer((_) async => const []);
    await tester.pumpWidget(envuelve());
    await tester.pumpAndSettle();
    expect(find.textContaining('No hay convocatorias'), findsOneWidget);
  });
}
