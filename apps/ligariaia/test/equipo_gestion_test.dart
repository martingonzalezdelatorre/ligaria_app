import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/api.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/categoria_edad.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/features/escuela/escuela_home.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

const _equipo = EquipoLite(
  id: 'eq1',
  nombre: 'Sub12',
  deporteId: 'tenis',
  categoria: CategoriaEquipo.alevin,
);

const _ana = Jugador(jugadorId: 'p1', nombre: 'Ana', apellidos: 'López');
const _eva = UsuarioEscuela(
  usuarioId: 'u1',
  email: 'eva@x.es',
  nombre: 'Eva Soto',
  rol: 'ENTRENADOR',
);

MockRepo _repo({bool enLiga = false}) {
  final repo = MockRepo();
  when(() => repo.usuarios('esc1')).thenAnswer((_) async => const []);
  when(() => repo.jugadoresOrg('esc1')).thenAnswer((_) async => const []);
  when(() => repo.equipos('esc1')).thenAnswer((_) async => const [_equipo]);
  when(() => repo.ligasAbiertas()).thenAnswer((_) async => const []);
  when(() => repo.inscripcionesEscuela(any())).thenAnswer(
    (_) async => [
      if (enLiga)
        const InscripcionVista(
          id: 'i1',
          ligaId: 'L1',
          equipoId: 'eq1',
          equipo: 'Sub12',
          escuelaId: 'esc1',
          escuela: '',
          estado: 'aceptada',
        ),
    ],
  );
  when(() => repo.misLigas()).thenAnswer((_) async => const []);
  when(() => repo.misInvitaciones()).thenAnswer((_) async => const []);
  when(() => repo.categorias(any())).thenAnswer((_) async => const []);
  when(() => repo.deportes()).thenAnswer((_) async => const []);
  when(() => repo.jugadores('eq1')).thenAnswer((_) async => const [_ana]);
  when(
    () => repo.entrenadoresEquipo('eq1'),
  ).thenAnswer((_) async => const [_eva]);
  return repo;
}

/// Abre la pantalla de la escuela y entra en el equipo «Sub12».
Future<void> _abrirEquipo(WidgetTester tester, MockRepo repo) async {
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
        home: Scaffold(
          body: EscuelaHome(escuelaId: 'esc1', escuelaNombre: 'Escuela A'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Equipos'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Sub12'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'la ficha del equipo lista entrenadores y jugadores con su botón de quitar',
    (tester) async {
      await _abrirEquipo(tester, _repo());
      expect(find.text('Eva Soto'), findsOneWidget);
      expect(find.text('Ana López'), findsOneWidget);
      expect(find.byKey(const Key('quitar-entrenador-u1')), findsOneWidget);
      expect(find.byKey(const Key('quitar-jugador-p1')), findsOneWidget);
      expect(find.byKey(const Key('editar-equipo')), findsOneWidget);
      expect(find.byKey(const Key('eliminar-equipo')), findsOneWidget);
    },
  );

  testWidgets('editar el equipo cambia nombre y categoría', (tester) async {
    final repo = _repo();
    when(
      () => repo.actualizarEquipo(
        any(),
        any(),
        categoria: any(named: 'categoria'),
      ),
    ).thenAnswer((_) async {});
    await _abrirEquipo(tester, repo);

    await tester.tap(find.byKey(const Key('editar-equipo')));
    await tester.pumpAndSettle();
    // El formulario parte de los datos actuales.
    expect(find.widgetWithText(TextFormField, 'Sub12'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('editar-equipo-nombre')),
      '  Sub14 A ',
    );
    await tester.tap(find.byKey(const Key('editar-equipo-categoria')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Infantil').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    verify(
      () => repo.actualizarEquipo(
        'eq1',
        'Sub14 A',
        categoria: CategoriaEquipo.infantil,
      ),
    ).called(1);
    expect(find.text('Equipo actualizado.'), findsOneWidget);
  });

  testWidgets('el nombre del equipo es obligatorio al editar', (tester) async {
    final repo = _repo();
    await _abrirEquipo(tester, repo);
    await tester.tap(find.byKey(const Key('editar-equipo')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('editar-equipo-nombre')),
      '   ',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Introduce un nombre'), findsOneWidget);
    verifyNever(
      () => repo.actualizarEquipo(
        any(),
        any(),
        categoria: any(named: 'categoria'),
      ),
    );
  });

  testWidgets(
    'un equipo inscrito en una liga no deja cambiar la categoría ni eliminarlo',
    (tester) async {
      final repo = _repo(enLiga: true);
      await _abrirEquipo(tester, repo);

      await tester.tap(find.byKey(const Key('editar-equipo')));
      await tester.pumpAndSettle();
      final categoria = tester.widget<DropdownButtonFormField<CategoriaEquipo>>(
        find.byKey(const Key('editar-equipo-categoria')),
      );
      expect(categoria.onChanged, isNull);
      expect(
        find.text(
          'La categoría no se puede cambiar mientras el equipo esté inscrito en una liga.',
        ),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(5, 5)); // cierra la hoja
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('eliminar-equipo')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No se puede eliminar ni cambiar de categoría un equipo inscrito en una liga.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('confirmar-eliminar-equipo')), findsNothing);
      verifyNever(() => repo.eliminarEquipo(any()));
    },
  );

  testWidgets('eliminar el equipo pide confirmación y vuelve a la lista', (
    tester,
  ) async {
    final repo = _repo();
    when(() => repo.eliminarEquipo('eq1')).thenAnswer((_) async {});
    await _abrirEquipo(tester, repo);

    await tester.tap(find.byKey(const Key('eliminar-equipo')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sub12 con su plantilla'), findsOneWidget);
    verifyNever(() => repo.eliminarEquipo(any()));

    await tester.tap(find.byKey(const Key('confirmar-eliminar-equipo')));
    await tester.pumpAndSettle();
    verify(() => repo.eliminarEquipo('eq1')).called(1);
    expect(find.text('Equipo eliminado.'), findsOneWidget);
    expect(
      find.byKey(const Key('eliminar-equipo')),
      findsNothing,
    ); // ya no está la ficha
  });

  testWidgets('cancelar la confirmación no elimina nada', (tester) async {
    final repo = _repo();
    await _abrirEquipo(tester, repo);
    await tester.tap(find.byKey(const Key('eliminar-equipo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    verifyNever(() => repo.eliminarEquipo(any()));
    expect(find.byKey(const Key('eliminar-equipo')), findsOneWidget);
  });

  testWidgets(
    'si el servidor rechaza eliminar por estar en una liga lo explica',
    (tester) async {
      final repo = _repo(); // el cliente aún no lo sabía
      when(() => repo.eliminarEquipo('eq1')).thenAnswer(
        (_) async => throw ApiException(
          409,
          'No se puede eliminar un equipo inscrito en una liga.',
          codigo: 'EQUIPO_EN_LIGA',
        ),
      );
      await _abrirEquipo(tester, repo);
      await tester.tap(find.byKey(const Key('eliminar-equipo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirmar-eliminar-equipo')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No se puede eliminar ni cambiar de categoría un equipo inscrito en una liga.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('eliminar-equipo')),
        findsOneWidget,
      ); // sigue en la ficha
    },
  );

  testWidgets('quitar un jugador del equipo pide confirmación', (tester) async {
    final repo = _repo();
    when(() => repo.quitarJugador('eq1', 'p1')).thenAnswer((_) async {});
    await _abrirEquipo(tester, repo);

    await tester.tap(find.byKey(const Key('quitar-jugador-p1')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Ana López dejará de estar en Sub12'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('confirmar-quitar')));
    await tester.pumpAndSettle();

    verify(() => repo.quitarJugador('eq1', 'p1')).called(1);
    expect(find.text('Jugador quitado del equipo.'), findsOneWidget);
    // La plantilla se vuelve a pedir tras quitarlo.
    verify(() => repo.jugadores('eq1')).called(greaterThan(1));
  });

  testWidgets('quitar un entrenador del equipo pide confirmación', (
    tester,
  ) async {
    final repo = _repo();
    when(() => repo.quitarEntrenador('eq1', 'u1')).thenAnswer((_) async {});
    await _abrirEquipo(tester, repo);

    await tester.tap(find.byKey(const Key('quitar-entrenador-u1')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Eva Soto dejará de entrenar a Sub12'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('confirmar-quitar')));
    await tester.pumpAndSettle();

    verify(() => repo.quitarEntrenador('eq1', 'u1')).called(1);
    expect(find.text('Entrenador quitado del equipo.'), findsOneWidget);
  });

  testWidgets(
    'al asignar entrenador no se ofrecen los que ya entrenan al equipo',
    (tester) async {
      final repo = _repo();
      when(() => repo.usuarios('esc1')).thenAnswer(
        (_) async => const [
          _eva,
          UsuarioEscuela(
            usuarioId: 'u2',
            email: 'leo@x.es',
            nombre: 'Leo Gil',
            rol: 'ENTRENADOR',
          ),
        ],
      );
      await _abrirEquipo(tester, repo);
      await tester.tap(find.byKey(const Key('asignar-entrenador')));
      await tester.pumpAndSettle();
      expect(find.text('Leo Gil'), findsOneWidget);
      expect(
        find.text('Eva Soto'),
        findsOneWidget,
      ); // solo la de la lista de entrenadores del equipo
    },
  );
}
