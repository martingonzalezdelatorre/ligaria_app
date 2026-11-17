// Pantallas por rol de la inscripción: tutor (editar las suyas), administración (gestionar) y entrenador (ficha mínima).
// El filtrado real se hace en servidor (ver backend/.../roles_inscripcion.test.ts); aquí se comprueba lo que la app pide y muestra.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/auth.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/features/inscripcion/alumnos_entrenador_tab.dart';
import 'package:ligariaia/features/inscripcion/inscripcion_controlador.dart';
import 'package:ligariaia/features/inscripcion/inscripcion_page.dart';
import 'package:ligariaia/features/inscripcion/inscripcion_repositorio.dart';
import 'package:ligariaia/features/inscripcion/inscripcion_tab.dart';
import 'package:ligariaia/features/inscripcion/inscripciones_admin_tab.dart';
import 'package:mocktail/mocktail.dart';
import 'inscripcion_test.dart' show FakeAuth, FakeRepo, configCompleta, nuevo, rellenar;

class MockLiga extends Mock implements LigaRepository {}

const resumen = InscripcionResumen(
    id: 'i1', orgId: 'org1', jugadorId: 'j1', nombre: 'Alumno', apellidos: 'Ficticio', temporada: '2026-2027', estado: 'PENDIENTE', nivel: 'INICIACION', numeroAlumno: 7);

Future<void> montar(WidgetTester tester, Widget hijo, FakeRepo repo, {List<Pertenencia> perts = const [], LigaRepository? liga}) async {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      inscripcionRepositorioProvider.overrideWithValue(repo),
      authRepositoryProvider.overrideWithValue(FakeAuth()),
      pertenenciasProvider.overrideWith((ref) async => perts),
      if (liga != null) ligaRepositoryProvider.overrideWithValue(liga),
    ],
    child: MaterialApp(home: Scaffold(body: hijo)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('tutor', () {
    testWidgets('ve la lista de sus inscripciones y puede abrir la edición (no si está de baja)', (tester) async {
      final repo = FakeRepo()
        ..inscripciones = [resumen, const InscripcionResumen(id: 'i2', orgId: 'org1', jugadorId: 'j2', nombre: 'Otro', apellidos: 'Ficticio', temporada: '2025-2026', estado: 'BAJA')];
      await montar(tester, const InscripcionTab(), repo,
          perts: const [Pertenencia(escuelaId: 'org1', escuela: 'Escuela A', rol: Rol.tutor, orgTipo: 'ESCUELA')]);
      expect(find.text('Mis inscripciones'), findsOneWidget);
      expect(find.text('Alumno Ficticio'), findsOneWidget);
      expect(find.textContaining('Pendiente'), findsOneWidget);
      expect(tester.widget<ListTile>(find.byKey(const Key('editar-i2'))).onTap, isNull, reason: 'una baja no se edita');
      expect(tester.widget<ListTile>(find.byKey(const Key('editar-i1'))).onTap, isNotNull);
    });

    test('editar: carga la inscripción del servidor, conserva su temporada y no crea otra', () async {
      final origen = nuevo(FakeRepo(config: configCompleta()));
      await origen.iniciar();
      rellenar(origen);
      final datos = origen.payload()
        ..['temporada'] = '2024-2025'
        ..['jugador_id'] = 'j1';
      final repo = FakeRepo(config: configCompleta())..cargada = InscripcionCargada(id: 'i1', estado: 'PENDIENTE', datos: datos);
      final c = InscripcionControlador(repo: repo, orgId: 'org1', inscripcionId: 'i1', esAdministracion: false, ahora: () => DateTime(2026, 9, 1));
      await c.iniciar();
      expect(c.editando, isTrue);
      expect(c.jugadorId, 'j1');
      expect(c.datos.alumno.nombre, 'Alumno');
      expect(c.temporada, '2024-2025', reason: 'la temporada es la de la inscripción, no la actual');
      c.firmaConfirmada = true;
      expect(await c.enviar(), isTrue);
      expect(repo.enviado!['jugador_id'], 'j1');
      expect(repo.enviado!['temporada'], '2024-2025');
    });

    test('un borrador posterior prevalece sobre lo guardado al editar', () async {
      final origen = nuevo(FakeRepo(config: configCompleta()));
      await origen.iniciar();
      rellenar(origen);
      final guardado = origen.payload()..['jugador_id'] = 'j1';
      final borr = (origen.payload()..['jugador_id'] = 'j1');
      (borr['alumno'] as Map)['nombre'] = 'Del borrador';
      final repo = FakeRepo(config: configCompleta(), borrador: BorradorRemoto(datos: borr, paso: 2))
        ..cargada = InscripcionCargada(id: 'i1', estado: 'PENDIENTE', datos: guardado);
      final c = InscripcionControlador(repo: repo, orgId: 'org1', inscripcionId: 'i1', esAdministracion: false);
      await c.iniciar();
      expect(c.datos.alumno.nombre, 'Del borrador');
      expect(c.paso, PasoInscripcion.deportivo);
    });

    testWidgets('la pantalla de edición abre con los datos cargados y el título de edición', (tester) async {
      final origen = nuevo(FakeRepo(config: configCompleta()));
      await origen.iniciar();
      rellenar(origen);
      final repo = FakeRepo(config: configCompleta())
        ..cargada = InscripcionCargada(id: 'i1', estado: 'PENDIENTE', datos: origen.payload()..['jugador_id'] = 'j1');
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [inscripcionRepositorioProvider.overrideWithValue(repo), authRepositoryProvider.overrideWithValue(FakeAuth())],
        child: const MaterialApp(home: InscripcionPage(orgId: 'org1', inscripcionId: 'i1')),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('Editar inscripción'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Alumno'), findsOneWidget);
    });
  });

  group('administración', () {
    testWidgets('ve todas las inscripciones de su escuela y cambia estado y grupo', (tester) async {
      final repo = FakeRepo()
        ..inscripciones = [resumen, const InscripcionResumen(id: 'x', orgId: 'otra', jugadorId: 'jx', nombre: 'Ajeno', apellidos: 'Ficticio', temporada: '2026-2027', estado: 'ACTIVA')];
      final liga = MockLiga();
      when(() => liga.equipos('org1')).thenAnswer((_) async => const [EquipoLite(id: 'g1', nombre: 'Grupo 1', deporteId: 'TENIS')]);
      await montar(tester, const InscripcionesAdminTab(escuelaId: 'org1'), repo, liga: liga);
      expect(find.textContaining('#7 · Alumno Ficticio'), findsOneWidget);
      expect(find.textContaining('Ajeno'), findsNothing, reason: 'solo las de su escuela');

      await tester.tap(find.byKey(const Key('estado-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Activa').last);
      await tester.pumpAndSettle();
      expect(repo.cambiosAdmin.single, {'id': 'i1', 'estado': 'ACTIVA', 'cambiarGrupo': false, 'grupo': null});

      await tester.tap(find.byKey(const Key('grupo-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grupo 1').last);
      await tester.pumpAndSettle();
      expect(repo.cambiosAdmin.last, {'id': 'i1', 'estado': null, 'cambiarGrupo': true, 'grupo': 'g1'});
    });

    testWidgets('si el servidor rechaza el cambio, avisa sin detalles', (tester) async {
      final repo = FakeRepo()
        ..inscripciones = [resumen]
        ..falloAdmin = true;
      final liga = MockLiga();
      when(() => liga.equipos('org1')).thenAnswer((_) async => const []);
      await montar(tester, const InscripcionesAdminTab(escuelaId: 'org1'), repo, liga: liga);
      await tester.tap(find.byKey(const Key('estado-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Baja').last);
      await tester.pumpAndSettle();
      expect(find.text('No se pudo actualizar la inscripción.'), findsOneWidget);
    });
  });

  group('derechos del interesado', () {
    testWidgets('el tutor exporta los datos de su alumno y puede copiarlos', (tester) async {
      final repo = FakeRepo()
        ..inscripciones = [resumen]
        ..exportacion = {'formato': 'ligaria-exportacion-alumno/1', 'jugador_id': 'j1'};
      await montar(tester, const InscripcionTab(), repo,
          perts: const [Pertenencia(escuelaId: 'org1', escuela: 'Escuela A', rol: Rol.tutor, orgTipo: 'ESCUELA')]);
      await tester.tap(find.byKey(const Key('exportar-i1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('ligaria-exportacion-alumno/1'), findsOneWidget);
      final copiado = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copiado.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.tap(find.byKey(const Key('exportacion-copiar')));
      await tester.pumpAndSettle();
      expect(find.text('Datos copiados. Guárdalos en un lugar seguro.'), findsOneWidget);
      expect(copiado.single, contains('ligaria-exportacion-alumno/1'));
    });

    testWidgets('si el servidor deniega la exportación, avisa sin mostrar datos', (tester) async {
      final repo = FakeRepo()
        ..inscripciones = [resumen]
        ..falloDerechos = true;
      await montar(tester, const InscripcionTab(), repo,
          perts: const [Pertenencia(escuelaId: 'org1', escuela: 'Escuela A', rol: Rol.tutor, orgTipo: 'ESCUELA')]);
      await tester.tap(find.byKey(const Key('exportar-i1')));
      await tester.pumpAndSettle();
      expect(find.text('No se pudieron exportar los datos.'), findsOneWidget);
      expect(find.byKey(const Key('exportacion-json')), findsNothing);
    });

    Future<FakeRepo> suprimir(WidgetTester tester, {String modo = 'ELIMINADO', bool confirmar = true}) async {
      final repo = FakeRepo()
        ..inscripciones = [resumen]
        ..modoSupresion = modo;
      final liga = MockLiga();
      when(() => liga.equipos('org1')).thenAnswer((_) async => const []);
      await montar(tester, const InscripcionesAdminTab(escuelaId: 'org1'), repo, liga: liga);
      await tester.tap(find.byKey(const Key('mas-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suprimir datos').last);
      await tester.pumpAndSettle();
      if (confirmar) {
        await tester.tap(find.byKey(const Key('supresion-confirmar')));
      } else {
        await tester.tap(find.text('Cancelar'));
      }
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('administración: la supresión pide confirmación y informa del modo aplicado', (tester) async {
      final repo = await suprimir(tester, modo: 'ANONIMIZADO');
      expect(repo.supresiones, ['j1']);
      expect(find.textContaining('Datos anonimizados'), findsOneWidget);
    });

    testWidgets('administración: eliminado por completo', (tester) async {
      await suprimir(tester);
      expect(find.text('Datos eliminados por completo.'), findsOneWidget);
    });

    testWidgets('administración: cancelar no suprime nada', (tester) async {
      final repo = await suprimir(tester, confirmar: false);
      expect(repo.supresiones, isEmpty);
    });
  });

  group('entrenador', () {
    testWidgets('lista sus alumnos (nombre, grupo y nivel) y la ficha solo muestra nivel, grupo, alergias y contacto', (tester) async {
      final repo = FakeRepo()
        ..alumnos = [const AlumnoEntrenador(inscripcionId: 'i1', nombre: 'Alumno', apellidos: 'Ficticio', nivel: 'INTERMEDIO', grupo: 'Grupo 1')]
        ..ficha = const FichaEntrenador(
            nombre: 'Alumno', apellidos: 'Ficticio', nivel: 'INTERMEDIO', grupo: 'Grupo 1', alergias: 'Frutos secos (ficticio)',
            contactoNombre: 'Contacto', contactoTelefono: '600000002', contactoParentesco: 'Abuela');
      await montar(tester, const AlumnosEntrenadorTab(), repo);
      expect(find.text('Alumno Ficticio'), findsOneWidget);
      expect(find.text('Grupo 1 · intermedio'), findsOneWidget);
      await tester.tap(find.byKey(const Key('alumno-i1')));
      await tester.pumpAndSettle();
      for (final t in ['Nivel', 'Grupo', 'Alergias', 'Contacto de emergencia', 'Teléfono', 'Parentesco']) {
        expect(find.textContaining('$t:', findRichText: true), findsOneWidget, reason: t);
      }
      expect(find.textContaining('Frutos secos (ficticio)', findRichText: true), findsOneWidget);
      // nada de documento, dirección, medicación, pago…
      for (final prohibido in ['Medicación', 'Documento', 'Dirección', 'IBAN', 'Lesiones', 'Enfermedades']) {
        expect(find.textContaining(prohibido), findsNothing, reason: prohibido);
      }
    });

    testWidgets('sin alumnos asignados muestra un estado vacío', (tester) async {
      await montar(tester, const AlumnosEntrenadorTab(), FakeRepo());
      expect(find.textContaining('Aún no tienes alumnos'), findsOneWidget);
    });

    testWidgets('si el servidor deniega la ficha, no se muestra nada sensible', (tester) async {
      final repo = _FichaDenegada()..alumnos = [const AlumnoEntrenador(inscripcionId: 'i1', nombre: 'Alumno', apellidos: 'Ficticio')];
      await montar(tester, const AlumnosEntrenadorTab(), repo);
      await tester.tap(find.byKey(const Key('alumno-i1')));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo cargar la ficha.'), findsOneWidget);
    });
  });
}

class _FichaDenegada extends FakeRepo {
  @override
  Future<FichaEntrenador> fichaEntrenador(String inscripcionId) async => throw StateError('SIN_PERMISO');
}
