import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/features/entrenador/entrenador_home.dart';
import 'package:ligariaia/features/entrenador/entrenos_tab.dart';
import 'package:ligariaia/features/partido/detalle_partido_page.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

EncuentroVista enc(
  String id,
  int jornada, {
  DateTime? fecha,
  String estado = 'programado',
}) => EncuentroVista(
  id: id,
  ligaId: 'L1',
  jornada: jornada,
  estado: estado,
  localId: 'A',
  local: 'Tenis A',
  visitanteId: 'B',
  visitante: 'Rival $id',
  fecha: fecha,
);

void main() {
  late MockRepo repo;

  Widget envuelve(Widget home) => ProviderScope(
    overrides: [ligaRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      locale: const Locale('es'),
      home: Scaffold(body: home),
    ),
  );

  setUp(() {
    repo = MockRepo();
    when(() => repo.misEquipos()).thenAnswer(
      (_) async => const [
        MiEquipo(
          equipoId: 'A',
          equipo: 'Tenis A',
          escuelaId: 's',
          escuela: 'Escuela A',
          rol: 'entrenador',
          ligaId: 'L1',
          liga: 'Liga infantil',
        ),
      ],
    );
    when(() => repo.jugadores(any())).thenAnswer((_) async => const []);
  });

  test('el siguiente partido va por fecha, no por jornada', () {
    final ahora = DateTime(2026, 3, 10, 12);
    final lista = [
      enc('pasado', 1, fecha: DateTime(2026, 3, 1)),
      enc('lejano', 2, fecha: DateTime(2026, 4, 1)),
      enc('cercano', 5, fecha: DateTime(2026, 3, 12)),
      enc('suspendido', 3, fecha: DateTime(2026, 3, 11), estado: 'suspendido'),
      enc('sinFecha', 1),
    ];
    expect(siguienteEncuentro(lista, ahora: ahora)!.id, 'cercano');
    expect(
      siguienteEncuentro([lista.first, lista.last], ahora: ahora)!.id,
      'sinFecha',
    );
    expect(siguienteEncuentro([lista.first], ahora: ahora), isNull);
  });

  testWidgets('el área tiene calendario y liga, y un jugado abre el detalle', (
    tester,
  ) async {
    when(
      () => repo.encuentros('L1'),
    ).thenAnswer((_) async => [enc('e1', 1, estado: 'finalizado')]);
    when(
      () => repo.detalleEncuentro('e1'),
    ).thenAnswer((_) async => const DetalleEncuentro(partidos: []));
    await tester.pumpWidget(envuelve(const EntrenadorHome()));
    await tester.pumpAndSettle();
    expect(find.text('Calendario'), findsOneWidget);
    expect(find.text('Liga'), findsOneWidget);

    await tester.tap(find.text('Partidos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rival e1'));
    await tester.pumpAndSettle();
    expect(find.byType(DetallePartidoPage), findsOneWidget);
  });

  testWidgets('un entreno se edita con sus datos ya rellenos', (tester) async {
    final fecha = DateTime(2026, 3, 12, 18);
    when(() => repo.misEntrenos()).thenAnswer(
      (_) async => [
        Entreno(
          id: 't1',
          equipoId: 'A',
          equipo: 'Tenis A',
          fecha: fecha,
          duracionMin: 90,
          lugar: 'Pista 1',
        ),
        Entreno(id: 't2', equipoId: 'Z', equipo: 'Ajeno', fecha: fecha),
      ],
    );
    when(
      () => repo.actualizarEntreno(
        't1',
        'A',
        fecha,
        duracionMin: 90,
        lugar: 'Pista 2',
        notas: '',
      ),
    ).thenAnswer((_) async {});
    await tester.pumpWidget(envuelve(const EntrenosTab()));
    await tester.pumpAndSettle();
    expect(find.text('Ajeno'), findsNothing); // no lo entreno

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Editar entreno'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('entreno-lugar')), 'Pista 2');
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    verify(
      () => repo.actualizarEntreno(
        't1',
        'A',
        fecha,
        duracionMin: 90,
        lugar: 'Pista 2',
        notas: '',
      ),
    ).called(1);
    expect(find.text('Entreno actualizado.'), findsOneWidget);
  });
}
