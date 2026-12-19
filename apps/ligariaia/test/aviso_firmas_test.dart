import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/derechos_repository.dart';
import 'package:ligariaia/data/textos_legales_repository.dart';
import 'package:ligariaia/features/alumno/aviso_firmas.dart';

import 'textos_legales_test.dart' show FakeTextos;

TextoPendiente pendiente(String id, {String jugador = 'j1'}) => TextoPendiente(
  jugadorId: jugador,
  jugadorNombre: 'Lucía García',
  textoId: id,
  titulo: 'Documento $id',
  contenido: 'Contenido $id',
  proceso: 'USO_IMAGEN',
  obligatorio: true,
  version: 1,
  esNuevaVersion: false,
);

Widget app(
  FakeTextos repo, {
  Map<String, ConsentimientoEstado> consentimientos = const {},
}) => ProviderScope(
  overrides: [
    textosLegalesRepositoryProvider.overrideWithValue(repo),
    misConsentimientosProvider.overrideWith((ref) async => consentimientos),
  ],
  child: const MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: Locale('es'),
    home: Scaffold(
      body: AvisoFirmas(child: Center(child: Text('contenido'))),
    ),
  ),
);

void tamano(WidgetTester t, double w, double h) {
  t.view.physicalSize = Size(w, h);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  setUp(reiniciarAvisoFirmas);

  testWidgets('sin documentos pendientes no se avisa', (t) async {
    tamano(t, 1200, 800);
    await t.pumpWidget(app(FakeTextos()));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('banner-firmas')), findsNothing);
    expect(find.text('contenido'), findsOneWidget);
  });

  testWidgets(
    'móvil: abre una pantalla completa y se firma desplegando el documento',
    (t) async {
      tamano(t, 390, 800);
      final repo = FakeTextos(pendientes: [pendiente('a'), pendiente('b')]);
      await t.pumpWidget(app(repo));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('panel-firmas-movil')), findsOneWidget);
      expect(find.text('Documentos por firmar'), findsOneWidget);
      expect(find.text('Documento b'), findsOneWidget);

      await t.tap(find.text('Documento a'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('firmar-j1/a')));
      await t.pumpAndSettle();
      expect(repo.aceptados, ['a@1']);

      await t.tap(find.text('Documento b'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('firmar-j1/b')));
      await t.pumpAndSettle();
      expect(
        find.text('Gracias, no te queda nada por firmar.'),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('firmas-cerrar')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('banner-firmas')), findsNothing);
    },
  );

  testWidgets('tablet: ventana centrada con la lista desplegable', (t) async {
    tamano(t, 768, 1024);
    await t.pumpWidget(app(FakeTextos(pendientes: [pendiente('a')])));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('panel-firmas-tablet')), findsOneWidget);
    expect(find.byKey(const Key('panel-firmas-ancho')), findsNothing);
  });

  testWidgets('escritorio / web: lista a la izquierda y lector a la derecha', (
    t,
  ) async {
    tamano(t, 1400, 900);
    final repo = FakeTextos(pendientes: [pendiente('a'), pendiente('b')]);
    await t.pumpWidget(app(repo));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('panel-firmas-ancho')), findsOneWidget);
    expect(
      find.text('Contenido a'),
      findsOneWidget,
    ); // el primero ya está abierto
    await t.tap(find.byKey(const Key('firma-j1/b')));
    await t.pumpAndSettle();
    expect(find.text('Contenido b'), findsOneWidget);
    await t.tap(find.byKey(const Key('firmar-j1/b')));
    await t.pumpAndSettle();
    expect(repo.aceptados, ['b@1']);
  });

  testWidgets(
    '«Más tarde» cierra el panel y deja el banner; el aviso no se repite solo',
    (t) async {
      tamano(t, 1400, 900);
      await t.pumpWidget(app(FakeTextos(pendientes: [pendiente('a')])));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('firmas-mas-tarde')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('panel-firmas-ancho')), findsNothing);
      expect(find.byKey(const Key('banner-firmas')), findsOneWidget);
      await t.tap(find.byKey(const Key('revisar-firmas')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('panel-firmas-ancho')), findsOneWidget);
    },
  );

  testWidgets(
    'con un consentimiento de menor pendiente no se abre el panel ni se lista aquí',
    (t) async {
      tamano(t, 1400, 900);
      await t.pumpWidget(
        app(
          FakeTextos(pendientes: [pendiente('a')]),
          consentimientos: const {
            'j1': ConsentimientoEstado(
              estado: 'pendiente',
              requerido: true,
              jugadorId: 'j1',
              nombre: 'Lucía',
              soyTutor: true,
            ),
          },
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('panel-firmas-ancho')), findsNothing);
      await t.tap(find.byKey(const Key('revisar-firmas')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('firma-j1/a')), findsOneWidget);
      expect(find.byKey(const Key('firma-j1/consentimiento')), findsNothing);
    },
  );
}
