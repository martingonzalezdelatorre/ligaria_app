import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/features/entrenador/resultado_form_page.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

void main() {
  const corto = (juegos: 4, sets: 1, superTiebreak: false);

  test('sets posibles según las reglas', () {
    const m = marcadorPorDefecto;
    expect(setValido(m, 6, 4, 1), isTrue);
    expect(setValido(m, 6, 7, 1), isTrue);
    expect(setValido(m, 6, 5, 1), isFalse);
    expect(setValido(m, 8, 2, 1), isFalse);
    expect(setValido(corto, 5, 4, 1), isTrue);
    expect(
      setValido((juegos: 9, sets: 1, superTiebreak: false), 9, 8, 1),
      isTrue,
    );
    const st = (juegos: 6, sets: 3, superTiebreak: true);
    expect(setValido(st, 10, 8, 3), isTrue);
    expect(setValido(st, 6, 3, 3), isFalse);
    expect(
      partidoDecidido(m, [
        [6, 4],
      ]),
      isFalse,
    );
    expect(
      partidoDecidido(m, [
        [6, 4],
        [6, 4],
      ]),
      isTrue,
    );
    expect(
      partidoDecidido(m, [
        [6, 4],
        [6, 4],
        [4, 6],
      ]),
      isFalse,
    );
  });

  testWidgets('el formulario aplica las reglas de la liga', (tester) async {
    registerFallbackValue(<String, dynamic>{});
    final repo = MockRepo();
    when(() => repo.misLigas()).thenAnswer(
      (_) async => [
        Liga.fromRow({
          'id': 'L1',
          'nombre': 'Liga',
          'estado': 'en_curso',
          'deporte': 'Pádel',
          'juegos_por_set': 4,
          'sets_por_partido': 1,
          'super_tiebreak': false,
        }),
      ],
    );
    when(() => repo.detalleEncuentro('e1')).thenAnswer(
      (_) async => const DetalleEncuentro(
        partidos: [PartidoDetalle(orden: 1, tipo: 'dobles')],
      ),
    );
    when(() => repo.jugadores(any())).thenAnswer((_) async => const []);
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ligaRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          locale: Locale('es'),
          home: ResultadoFormPage(
            encuentro: EncuentroVista(
              id: 'e1',
              ligaId: 'L1',
              jornada: 1,
              estado: 'programado',
              localId: 'A',
              local: 'Local',
              visitanteId: 'B',
              visitante: 'Visita',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sets a 4 juegos · al mejor de 1'), findsOneWidget);
    expect(find.byKey(const Key('mas-set-0')), findsNothing); // un solo set

    await tester.enterText(find.byKey(const Key('set-0-0-l')), '6');
    await tester.enterText(find.byKey(const Key('set-0-0-v')), '2');
    await tester.tap(find.text('Guardar resultado'));
    await tester.pump();
    expect(
      find.text('Partido 1: el marcador del set 1 no es posible.'),
      findsOneWidget,
    );
    verifyNever(() => repo.registrarResultado(any(), any()));
  });
}
