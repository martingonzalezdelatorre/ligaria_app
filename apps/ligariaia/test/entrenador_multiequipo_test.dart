import 'package:ligariaia/core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/features/entrenador/entrenador_home.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

MiEquipo eq(String id, String nombre, String liga) => MiEquipo(
  equipoId: id,
  equipo: nombre,
  escuelaId: 's',
  escuela: 'Escuela',
  rol: 'entrenador',
  ligaId: liga,
  liga: 'Liga $liga',
);

EncuentroVista enc(String id, String lid, String l, String vid, String v) =>
    EncuentroVista(
      id: id,
      ligaId: 'L1',
      jornada: 1,
      estado: 'programado',
      localId: lid,
      local: l,
      visitanteId: vid,
      visitante: v,
    );

void main() {
  testWidgets('con varios equipos, el selector limita los encuentros a uno', (
    tester,
  ) async {
    final repo = MockRepo();
    when(
      () => repo.misEquipos(),
    ).thenAnswer((_) async => [eq('A', 'Infantil A', 'L1'), eq('B', 'Cadete B', 'L1')]);
    when(() => repo.jugadores(any())).thenAnswer((_) async => const []);
    when(() => repo.encuentros('L1')).thenAnswer(
      (_) async => [
        enc('e1', 'A', 'Infantil A', 'X', 'Rival X'),
        enc('e2', 'B', 'Cadete B', 'Y', 'Rival Y'),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ligaRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          locale: const Locale('es'),
          home: const Scaffold(body: EntrenadorHome()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('equipo-activo-todos')), findsOneWidget);

    await tester.tap(find.text('Partidos'));
    await tester.pumpAndSettle();
    expect(find.text('Rival X'), findsOneWidget);
    expect(find.text('Rival Y'), findsOneWidget);

    await tester.tap(find.byKey(const Key('equipo-activo-B')));
    await tester.pumpAndSettle();
    expect(find.text('Rival X'), findsNothing);
    expect(find.text('Rival Y'), findsOneWidget);
  });
}
