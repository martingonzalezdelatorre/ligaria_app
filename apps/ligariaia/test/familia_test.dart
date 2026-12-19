import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/derechos_repository.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart' hide ResumenLiga;
import 'package:ligariaia/data/tutores_repository.dart';
import 'package:ligariaia/features/alumno/ficha_tab.dart';
import 'package:ligariaia/features/alumno/liga_tab.dart';
import 'package:ligariaia/features/calendario/calendario.dart';
import 'package:mocktail/mocktail.dart';

class MockRepo extends Mock implements LigaRepository {}

class MockTutores extends Mock implements TutoresRepository {}

class MockDerechos extends Mock implements DerechosRepository {}

MiEquipo equipo(String id, String nombre, String rol) => MiEquipo(
  equipoId: id,
  equipo: nombre,
  escuelaId: 's',
  escuela: 'Escuela',
  rol: rol,
  ligaId: 'L1',
  liga: 'Liga',
);

void main() {
  late MockRepo repo;
  late MockTutores tutores;
  late MockDerechos derechos;

  Widget envuelve(Widget home) => ProviderScope(
    overrides: [
      ligaRepositoryProvider.overrideWithValue(repo),
      tutoresRepositoryProvider.overrideWithValue(tutores),
      derechosRepositoryProvider.overrideWithValue(derechos),
    ],
    child: MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      locale: const Locale('es'),
      home: Scaffold(body: home),
    ),
  );

  setUp(() {
    repo = MockRepo();
    tutores = MockTutores();
    derechos = MockDerechos();
    when(() => derechos.consentimientos()).thenAnswer((_) async => {});
    when(() => repo.misEquipos()).thenAnswer(
      (_) async => [
        equipo('A', 'Alevín', 'tutor'),
        equipo('B', 'Benjamín', 'tutor'),
        equipo('C', 'Cadete', 'entrenador'),
      ],
    );
    when(() => repo.misJugadoresPorEquipo()).thenAnswer(
      (_) async => const [
        JugadorMio(equipoId: 'A', jugadorId: '1', nombre: 'Leo'),
        JugadorMio(equipoId: 'B', jugadorId: '2', nombre: 'Eva'),
      ],
    );
  });

  testWidgets(
    'el calendario de familia dice de qué hijo es y no mezcla los que entreno',
    (tester) async {
      final fecha = DateTime.now().add(const Duration(days: 2));
      when(() => repo.encuentros('L1')).thenAnswer((_) async => const []);
      when(() => repo.misEntrenos()).thenAnswer(
        (_) async => [
          Entreno(id: '1', equipoId: 'A', equipo: 'Alevín', fecha: fecha),
          Entreno(id: '2', equipoId: 'B', equipo: 'Benjamín', fecha: fecha),
          Entreno(id: '3', equipoId: 'C', equipo: 'Cadete', fecha: fecha),
        ],
      );
      await tester.pumpWidget(envuelve(const CalendarioTab()));
      await tester.pumpAndSettle();
      expect(find.text('Leo'), findsOneWidget);
      expect(find.text('Eva'), findsOneWidget);
      expect(find.text('Cadete'), findsNothing);
    },
  );

  testWidgets('el resumen de la liga muestra los equipos de los dos hijos', (
    tester,
  ) async {
    when(() => repo.encuentros('L1')).thenAnswer((_) async => const []);
    when(() => repo.clasificacion('L1')).thenAnswer((_) async => const []);
    await tester.pumpWidget(
      envuelve(
        ResumenLiga(
          liga: Liga.fromRow(const {
            'id': 'L1',
            'nombre': 'Liga',
            'estado': 'en_curso',
          }),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Leo · Alevín'), findsOneWidget);
    expect(find.text('Eva · Benjamín'), findsOneWidget);
    expect(find.textContaining('Cadete'), findsNothing);
  });

  testWidgets('la ficha de un hijo se edita y se elimina', (tester) async {
    when(() => repo.misFichas()).thenAnswer(
      (_) async => [
        Ficha(
          jugadorId: '1',
          nombre: 'Leo',
          apellidos: 'Gómez',
          fechaNacimiento: DateTime(2018, 5, 4),
          relacion: 'tutor',
        ),
      ],
    );
    when(
      () => tutores.editarHijo('1', 'Leonardo', 'Gómez', DateTime(2018, 5, 4)),
    ).thenAnswer((_) async {});
    when(() => tutores.borrarHijo('1')).thenThrow(Exception('ficha en uso'));
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(envuelve(const FichaDetallePage(jugadorId: '1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('editar-hijo')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('hijo-nombre')), 'Leonardo');
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    verify(
      () => tutores.editarHijo('1', 'Leonardo', 'Gómez', DateTime(2018, 5, 4)),
    ).called(1);

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('borrar-hijo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmar-borrar-hijo')));
    await tester.pumpAndSettle();
    expect(find.textContaining('pide a tu escuela'), findsOneWidget);
  });

  testWidgets('el tutor da y retira el consentimiento de un menor de 14 años', (
    tester,
  ) async {
    when(() => repo.misFichas()).thenAnswer(
      (_) async => [
        Ficha(
          jugadorId: '1',
          escuela: 'Escuela Norte',
          nombre: 'Leo',
          apellidos: 'Gómez',
          fechaNacimiento: DateTime.now().subtract(
            const Duration(days: 365 * 9),
          ),
          relacion: 'tutor',
        ),
      ],
    );
    var dado = false;
    when(() => derechos.consentimientos()).thenAnswer(
      (_) async => {
        '1': ConsentimientoEstado(
          estado: dado ? 'otorgado' : 'pendiente',
          requerido: true,
          otorgadoEn: dado ? DateTime(2026, 12, 14) : null,
          jugadorId: '1',
          nombre: 'Leo',
          apellidos: 'Gómez',
          soyTutor: true,
          escuela: 'Escuela Norte',
        ),
      },
    );
    when(
      () => derechos.darConsentimiento('1'),
    ).thenAnswer((_) async => dado = true);
    when(
      () => derechos.retirarConsentimiento('1'),
    ).thenAnswer((_) async => dado = false);
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(envuelve(const FichaDetallePage(jugadorId: '1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tarjeta-consentimiento')), findsOneWidget);
    expect(
      find.textContaining('Escuela Norte a tratar los datos'),
      findsOneWidget,
    );
    expect(find.text('Falta tu consentimiento como tutor'), findsOneWidget);
    // «Dar» abre el documento completo: no se acepta con un solo toque.
    await tester.tap(find.byKey(const Key('dar-consentimiento')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('consentimiento-texto')), findsOneWidget);
    verifyNever(() => derechos.darConsentimiento('1'));
    await tester.tap(find.byKey(const Key('consentimiento-leido')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('consentimiento-confirmar')));
    await tester.pumpAndSettle();
    verify(() => derechos.darConsentimiento('1')).called(1);
    expect(find.textContaining('Consentimiento otorgado el'), findsOneWidget);

    await tester.tap(find.byKey(const Key('retirar-consentimiento')));
    await tester.pumpAndSettle();
    verify(() => derechos.retirarConsentimiento('1')).called(1);
    expect(find.text('Falta tu consentimiento como tutor'), findsOneWidget);
  });

  testWidgets('un menor de 14 años sin servidor 0028 no muestra la tarjeta', (
    tester,
  ) async {
    when(() => repo.misFichas()).thenAnswer(
      (_) async => [
        Ficha(
          jugadorId: '1',
          nombre: 'Leo',
          apellidos: 'Gómez',
          fechaNacimiento: DateTime.now().subtract(
            const Duration(days: 365 * 9),
          ),
          relacion: 'tutor',
        ),
      ],
    );
    when(() => derechos.consentimientos()).thenThrow(Exception('no existe'));
    await tester.pumpWidget(envuelve(const FichaDetallePage(jugadorId: '1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tarjeta-consentimiento')), findsNothing);
  });
}
