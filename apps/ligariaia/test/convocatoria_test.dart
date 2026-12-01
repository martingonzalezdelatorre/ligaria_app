import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/features/partido/convocatoria.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

Convocatoria c(
  String jugador,
  String nombre, {
  bool convocado = false,
  bool esMio = false,
  bool puedeResponder = false,
  bool gestiona = false,
}) => Convocatoria(
  encuentroId: 'e1',
  equipoId: 'A',
  equipo: 'Alevín',
  jugadorId: jugador,
  nombre: nombre,
  convocado: convocado,
  esMio: esMio,
  puedeResponder: puedeResponder,
  gestiona: gestiona,
);

void main() {
  late MockRepo repo;

  Future<void> abrir(WidgetTester tester, List<Convocatoria> lista) async {
    when(
      () => repo.convocatorias(encuentroId: 'e1'),
    ).thenAnswer((_) async => lista);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ligaRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          locale: Locale('es'),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SeccionConvocatoria(encuentroId: 'e1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => repo = MockRepo());

  testWidgets('la familia apunta a un hijo y aprueba la convocatoria de otro', (
    tester,
  ) async {
    when(
      () => repo.responderConvocatoria('e1', any(), any()),
    ).thenAnswer((_) async {});
    await abrir(tester, [
      c('1', 'Leo G.', esMio: true, puedeResponder: true),
      c('2', 'Eva G.', convocado: true, esMio: true, puedeResponder: true),
    ]);
    expect(find.text('Apuntar al partido'), findsOneWidget);
    expect(find.text('Aprobar convocatoria'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);

    await tester.tap(find.byKey(const Key('asiste-2')));
    await tester.pumpAndSettle();
    verify(() => repo.responderConvocatoria('e1', '2', true)).called(1);
  });

  testWidgets('el entrenador marca a los convocados', (tester) async {
    when(() => repo.convocar('e1', 'A', ['1', '2'])).thenAnswer((_) async {});
    await abrir(tester, [
      c('1', 'Leo G.', convocado: true, gestiona: true),
      c('2', 'Eva G.', gestiona: true),
    ]);
    await tester.tap(find.byKey(const Key('convocar-2')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('guardar-convocatoria-A')));
    await tester.pumpAndSettle();
    verify(() => repo.convocar('e1', 'A', ['1', '2'])).called(1);
    expect(find.text('Convocatoria guardada.'), findsOneWidget);
  });
}
