import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/auth.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/textos_legales_repository.dart';
import 'package:ligariaia/features/administracion/textos_legales_page.dart';
import 'package:ligariaia/features/alumno/textos_pendientes.dart';
import 'package:ligariaia/features/home/home_page.dart';

class FakeTextos implements TextosLegalesRepository {
  FakeTextos({List<TextoLegal>? textos, List<TextoPendiente>? pendientes})
    : textos = textos ?? [],
      pendientes_ = pendientes ?? [];
  final List<TextoLegal> textos;
  final List<TextoPendiente> pendientes_;
  final aceptados = <String>[];
  final guardados = <Map<String, Object?>>[];

  @override
  Future<List<TextoLegal>> listar(String orgId) async => List.of(textos);

  @override
  Future<void> guardar(
    String orgId, {
    String? id,
    required String titulo,
    required String contenido,
    required String proceso,
    required bool activo,
    required bool obligatorio,
  }) async {
    guardados.add({
      'id': id,
      'titulo': titulo,
      'proceso': proceso,
      'activo': activo,
    });
    textos.add(
      TextoLegal(
        id: 't${textos.length + 1}',
        titulo: titulo,
        contenido: contenido,
        proceso: proceso,
        activo: activo,
        obligatorio: obligatorio,
        version: 1,
      ),
    );
  }

  @override
  Future<void> cambiarActivo(String id, bool activo) async {
    final i = textos.indexWhere((t) => t.id == id);
    final t = textos[i];
    textos[i] = TextoLegal(
      id: t.id,
      titulo: t.titulo,
      contenido: t.contenido,
      proceso: t.proceso,
      activo: activo,
      obligatorio: t.obligatorio,
      version: t.version,
    );
  }

  @override
  Future<void> eliminar(String id) async =>
      textos.removeWhere((t) => t.id == id);

  @override
  Future<List<TextoLegalVersion>> versiones(String id) async => [];

  @override
  Future<List<TextoPendiente>> pendientes({
    String? jugadorId,
    String? proceso,
  }) async => List.of(pendientes_);

  @override
  Future<void> aceptar(String jugadorId, String textoId, int version) async {
    aceptados.add('$textoId@$version');
    pendientes_.removeWhere((p) => p.textoId == textoId);
  }
}

Widget envuelto(FakeTextos repo, Widget hijo) => ProviderScope(
  overrides: [textosLegalesRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: const Locale('es'),
    home: Scaffold(body: hijo),
  ),
);

void main() {
  testWidgets(
    'crear un texto legal, activarlo/desactivarlo y verlo en la lista',
    (tester) async {
      final repo = FakeTextos();
      await tester.pumpWidget(
        envuelto(repo, const TextosLegalesPage(orgId: 'o1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aún no hay textos legales.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('anadir-texto-legal')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('texto-titulo')),
        'Uso de imagen',
      );
      await tester.enterText(
        find.byKey(const Key('texto-contenido')),
        'Autorizo el uso de la imagen…',
      );
      await tester.tap(find.byKey(const Key('guardar-texto-legal')));
      await tester.pumpAndSettle();

      expect(repo.guardados.single['proceso'], 'ALTA_JUGADOR');
      final tarjeta = find.byKey(const Key('texto-legal-t1'));
      Finder enTarjeta(String texto) =>
          find.descendant(of: tarjeta, matching: find.text(texto));
      expect(enTarjeta('Uso de imagen'), findsOneWidget);
      expect(enTarjeta('Alta de jugador'), findsOneWidget);
      expect(enTarjeta('Activo'), findsOneWidget);

      await tester.tap(find.byKey(const Key('activo-t1')));
      await tester.pumpAndSettle();
      expect(enTarjeta('Inactivo'), findsOneWidget);
      expect(repo.textos.single.activo, isFalse);
    },
  );

  testWidgets('no se guarda un texto sin título ni contenido', (tester) async {
    final repo = FakeTextos();
    await tester.pumpWidget(
      envuelto(repo, const TextosLegalesPage(orgId: 'o1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('anadir-texto-legal')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guardar-texto-legal')));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un título y un texto.'), findsOneWidget);
    expect(repo.guardados, isEmpty);
  });

  testWidgets('editar un texto ya firmado avisa de la versión nueva', (
    tester,
  ) async {
    final repo = FakeTextos(
      textos: [
        const TextoLegal(
          id: 't1',
          titulo: 'Consentimiento',
          contenido: 'v1',
          proceso: 'ALTA_JUGADOR',
          activo: true,
          obligatorio: true,
          version: 1,
          aceptaciones: 3,
        ),
      ],
    );
    await tester.pumpWidget(
      envuelto(repo, const TextosLegalesPage(orgId: 'o1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Consentimiento'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aviso-nueva-version')), findsNothing);
    await tester.enterText(find.byKey(const Key('texto-contenido')), 'v2');
    await tester.pump();
    expect(find.byKey(const Key('aviso-nueva-version')), findsOneWidget);
    expect(find.textContaining('versión 2'), findsOneWidget);
  });

  testWidgets('el tutor ve el texto pendiente y lo acepta', (tester) async {
    final repo = FakeTextos(
      pendientes: [
        const TextoPendiente(
          jugadorId: 'j1',
          jugadorNombre: 'Lucía',
          textoId: 't1',
          titulo: 'Consentimiento',
          contenido: 'Texto largo',
          proceso: 'ALTA_JUGADOR',
          obligatorio: true,
          version: 2,
          esNuevaVersion: true,
        ),
      ],
    );
    await tester.pumpWidget(
      envuelto(repo, const TextosPendientes(jugadorId: 'j1')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Textos pendientes de aceptar'), findsOneWidget);
    expect(find.textContaining('Versión nueva'), findsOneWidget);
    await tester.tap(find.text('Consentimiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('aceptar-t1')));
    await tester.pumpAndSettle();
    expect(repo.aceptados, ['t1@2']);
    expect(find.byKey(const Key('textos-pendientes')), findsNothing);
  });

  test(
    'Administración aparece para admin de escuela y organizador, no para co-organizador',
    () {
      List<String> ids(List<Pertenencia> p) =>
          areasDe(p).map((a) => a.id).toList();
      expect(
        ids(const [
          Pertenencia(escuelaId: 'e1', escuela: 'A', rol: Rol.adminEscuela),
        ]),
        contains('admin-e1'),
      );
      expect(
        ids(const [
          Pertenencia(escuelaId: 'e1', escuela: 'A', rol: Rol.organizadorLiga),
        ]),
        contains('admin-e1'),
      );
      expect(
        ids(const [
          Pertenencia(
            escuelaId: 'e1',
            escuela: 'A',
            rol: Rol.organizadorLiga,
            coorganizador: true,
          ),
        ]).where((i) => i.startsWith('admin-')),
        isEmpty,
      );
      // Administrador y organizador de la misma organización: una sola entrada.
      expect(
        ids(const [
          Pertenencia(escuelaId: 'e1', escuela: 'A', rol: Rol.adminEscuela),
          Pertenencia(escuelaId: 'e1', escuela: 'A', rol: Rol.organizadorLiga),
        ]).where((i) => i == 'admin-e1').length,
        1,
      );
      expect(
        ids(const [Pertenencia(escuelaId: 'e1', escuela: 'A', rol: Rol.tutor)]),
        isNot(contains('admin-e1')),
      );
    },
  );

  testWidgets('móvil: el formulario ocupa toda la pantalla y se puede filtrar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakeTextos();
    await tester.pumpWidget(
      envuelto(repo, const TextosLegalesPage(orgId: 'o1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('anadir-texto-legal')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(tester.getSize(find.byType(Dialog)).width, 390);
    await tester.enterText(find.byKey(const Key('texto-titulo')), 'Imagen');
    await tester.enterText(find.byKey(const Key('texto-contenido')), 'Texto');
    await tester.tap(find.byKey(const Key('guardar-texto-legal')));
    await tester.pumpAndSettle();

    // Resumen y filtro: sin textos de otros procesos, filtrar por uno vacío no deja tarjetas.
    expect(find.byKey(const Key('resumen-activos')), findsOneWidget);
    expect(find.byKey(const Key('texto-legal-t1')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('filtro-USO_IMAGEN')));
    await tester.tap(find.byKey(const Key('filtro-USO_IMAGEN')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('texto-legal-t1')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('filtro-todos')));
    await tester.tap(find.byKey(const Key('filtro-todos')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('texto-legal-t1')), findsOneWidget);
  });
}
