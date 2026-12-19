import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/data/derechos_repository.dart';
import 'package:ligariaia/features/consentimiento/aviso_consentimiento.dart';
import 'package:ligariaia/features/consentimiento/consentimiento_texto.dart';
import 'package:ligariaia/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockDerechos extends Mock implements DerechosRepository {}

ConsentimientoEstado menor({
  String estado = 'pendiente',
  bool soyTutor = true,
  bool requerido = true,
  String nombre = 'Leo',
}) => ConsentimientoEstado(
  estado: estado,
  requerido: requerido,
  jugadorId: nombre,
  nombre: nombre,
  apellidos: 'Gómez',
  soyTutor: soyTutor,
  escuela: 'Escuela Norte',
  escuelaCif: 'G12345678',
  escuelaDireccion: 'Calle Mayor 1, Madrid',
  escuelaEmail: 'info@norte.es',
);

void main() {
  late MockDerechos derechos;
  late Map<String, ConsentimientoEstado> estado;

  Widget app() => ProviderScope(
    overrides: [derechosRepositoryProvider.overrideWithValue(derechos)],
    child: MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      locale: const Locale('es'),
      home: const PuertaConsentimiento(
        child: Scaffold(
          body: Column(children: [BannerConsentimiento(), Text('inicio')]),
        ),
      ),
    ),
  );

  setUp(() {
    derechos = MockDerechos();
    estado = {};
    when(() => derechos.consentimientos()).thenAnswer((_) async => estado);
    when(() => derechos.darConsentimiento(any())).thenAnswer((_) async {
      estado = {
        for (final e in estado.entries)
          e.key: menor(estado: 'otorgado', nombre: e.key),
      };
    });
  });

  testWidgets('al entrar, un tutor sin consentimiento ve primero el aviso', (
    tester,
  ) async {
    estado = {'Leo': menor()};
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aviso-consentimiento')), findsOneWidget);
    expect(find.textContaining('Leo'), findsWidgets);
    expect(
      find.descendant(
        of: find.byKey(const Key('aviso-consentimiento')),
        matching: find.text('Leer y dar consentimiento'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    '«Más tarde» cierra el aviso y deja el banner visible; no vuelve a salir',
    (tester) async {
      estado = {'Leo': menor()};
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('aviso-consentimiento-mas-tarde')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('aviso-consentimiento')), findsNothing);
      expect(find.byKey(const Key('banner-consentimiento')), findsOneWidget);
      expect(find.text('Falta tu consentimiento para Leo'), findsOneWidget);
      verifyNever(() => derechos.darConsentimiento(any()));
    },
  );

  testWidgets(
    'el aviso lleva al documento; solo se confirma tras leerlo y marcar la declaración',
    (tester) async {
      estado = {'Leo': menor()};
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('aviso-consentimiento-ir')));
      await tester.pumpAndSettle();

      // El documento muestra al responsable, al menor y la versión del texto.
      expect(find.byKey(const Key('consentimiento-texto')), findsOneWidget);
      expect(find.textContaining('Escuela Norte'), findsWidgets);
      expect(find.textContaining('G12345678'), findsOneWidget);
      expect(find.text('1. Responsable del tratamiento'), findsOneWidget);
      expect(find.textContaining(versionTextoConsentimiento), findsOneWidget);

      FilledButton boton() => tester.widget<FilledButton>(
        find.byKey(const Key('consentimiento-confirmar')),
      );
      expect(
        boton().onPressed,
        isNull,
      ); // sin marcar la declaración no se puede confirmar
      await tester.tap(find.byKey(const Key('consentimiento-leido')));
      await tester.pumpAndSettle();
      expect(boton().onPressed, isNotNull);
      await tester.tap(find.byKey(const Key('consentimiento-confirmar')));
      await tester.pumpAndSettle();

      verify(() => derechos.darConsentimiento('Leo')).called(1);
      expect(
        find.byKey(const Key('banner-consentimiento')),
        findsNothing,
      ); // ya no falta nada
      expect(find.text('inicio'), findsOneWidget);
    },
  );

  testWidgets('con dos menores pendientes se piden uno tras otro', (
    tester,
  ) async {
    estado = {'Leo': menor(), 'Eva': menor(nombre: 'Eva')};
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('aviso-consentimiento-ir')));
    await tester.pumpAndSettle();
    for (final n in ['Leo', 'Eva']) {
      expect(find.text('$n Gómez'), findsWidgets);
      await tester.tap(find.byKey(const Key('consentimiento-leido')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('consentimiento-confirmar')));
      await tester.pumpAndSettle();
    }
    verify(() => derechos.darConsentimiento('Leo')).called(1);
    verify(() => derechos.darConsentimiento('Eva')).called(1);
  });

  testWidgets('«Ahora no» en el documento no registra nada', (tester) async {
    estado = {'Leo': menor()};
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('aviso-consentimiento-ir')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('consentimiento-ahora-no')));
    await tester.pumpAndSettle();
    verifyNever(() => derechos.darConsentimiento(any()));
    expect(find.byKey(const Key('banner-consentimiento')), findsOneWidget);
  });

  for (final c in {
    'quien administra la escuela pero no es el tutor': menor(soyTutor: false),
    'un consentimiento ya otorgado': menor(estado: 'otorgado'),
    'un consentimiento retirado a propósito': menor(estado: 'retirado'),
    'un menor de 14 a 17 años (lo da él mismo)': menor(requerido: false),
  }.entries) {
    testWidgets('no se avisa en el caso de ${c.key}', (tester) async {
      estado = {'Leo': c.value};
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('aviso-consentimiento')), findsNothing);
      expect(find.byKey(const Key('banner-consentimiento')), findsNothing);
    });
  }

  test(
    'el texto legal está completo y personalizado, en español y en inglés',
    () {
      const d = DatosConsentimiento(
        menor: 'Leo Gómez',
        escuela: 'Escuela Norte',
        cif: 'G1',
        direccion: 'C/ Mayor 1',
        email: 'a@b.es',
      );
      for (final idioma in idiomasTextoConsentimiento) {
        final s = seccionesConsentimiento(idioma, d);
        expect(s.length, 8);
        final todo = s.expand((x) => x.parrafos).join(' ');
        expect(todo, contains('Escuela Norte'));
        expect(todo, contains('Leo Gómez'));
        expect(todo, contains('aepd.es'));
        expect(todo, contains('hola@ligaria.es'));
        expect(s.first.parrafos.first, contains('G1'));
      }
    },
  );
}
