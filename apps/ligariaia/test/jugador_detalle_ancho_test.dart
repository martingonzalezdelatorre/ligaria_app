import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/models.dart';
import 'package:ligariaia/data/tutores_repository.dart';
import 'package:ligariaia/features/escuela/jugador_detalle_ancho.dart';

final _jugador = JugadorLite(
  id: 'j1',
  nombre: 'Patricia',
  apellidos: 'Granados Palacios',
  fechaNacimiento: DateTime(2014, 6, 16),
);
const _madre = TutorJugador(
  nombre: 'Amparo Palacios Miralles',
  email: 'amparo@example.com',
  parentesco: 'madre',
  telefono: '897898989',
  pendiente: true,
);
const _padre = TutorJugador(
  nombre: 'Luis Granados',
  email: 'luis@example.com',
  parentesco: 'padre',
);

Future<void> _abrir(
  WidgetTester tester, {
  required Size tam,
  List<TutorJugador> tutores = const [_madre],
  bool sinConsentimiento = true,
  VoidCallback? onAnadir,
  VoidCallback? onInvitarAlumno,
  ValueChanged<List<TutorJugador>>? onReenviar,
  ValueChanged<TutorJugador>? onEditar,
}) async {
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        AppL10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppL10n.supportedLocales,
      locale: const Locale('es'),
      home: Scaffold(
        body: JugadorDetalleAncho(
          jugador: _jugador,
          tutores: tutores,
          maxTutores: 2,
          sinConsentimiento: sinConsentimiento,
          onAnadirTutor: onAnadir ?? () {},
          onInvitarAlumno: onInvitarAlumno ?? () {},
          onReenviar: onReenviar ?? (_) {},
          onEditarTutor: onEditar ?? (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('escritorio: ficha del jugador y tutores en dos columnas', (
    tester,
  ) async {
    await _abrir(tester, tam: const Size(1400, 900));
    expect(find.text('Patricia Granados Palacios'), findsOneWidget);
    expect(find.text('Sin consentimiento del tutor'), findsOneWidget);
    expect(find.text('Tutores'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Amparo Palacios Miralles'), findsOneWidget);
    expect(find.text('amparo@example.com'), findsOneWidget);
    expect(find.text('897898989'), findsOneWidget);
    expect(find.text('pendiente'), findsOneWidget);
    // La ficha queda a la izquierda de los tutores y a la misma altura (no apilados).
    final ficha = tester.getTopLeft(find.text('Patricia Granados Palacios'));
    final tutores = tester.getTopLeft(find.text('Tutores'));
    expect(tutores.dx, greaterThan(ficha.dx));
    expect((tutores.dy - ficha.dy).abs(), lessThan(80));
  });

  testWidgets('tablet: ficha y tutores se apilan', (tester) async {
    await _abrir(tester, tam: const Size(768, 1000));
    final ficha = tester.getTopLeft(find.text('Patricia Granados Palacios'));
    final tutores = tester.getTopLeft(find.text('Tutores'));
    expect(tutores.dy, greaterThan(ficha.dy + 150));
    expect(find.text('Amparo Palacios Miralles'), findsOneWidget);
  });

  testWidgets('las acciones están a la vista y avisan', (tester) async {
    var alumno = 0, nuevo = 0;
    List<TutorJugador>? reenviados;
    TutorJugador? editado;
    await _abrir(
      tester,
      tam: const Size(1400, 900),
      onAnadir: () => nuevo++,
      onInvitarAlumno: () => alumno++,
      onReenviar: (l) => reenviados = l,
      onEditar: (t) => editado = t,
    );
    await tester.tap(find.byKey(const Key('anadir-tutor-detalle')));
    await tester.tap(find.byKey(const Key('invitar-alumno-detalle')));
    await tester.tap(find.byKey(const Key('reenviar-amparo@example.com')));
    await tester.tap(find.byKey(const Key('editar-amparo@example.com')));
    expect(nuevo, 1);
    expect(alumno, 1);
    expect(reenviados, [_madre]);
    expect(editado, _madre);

    await tester.tap(find.byKey(const Key('reenviar-todas-detalle')));
    expect(reenviados, [_madre]);
  });

  testWidgets('con dos tutores no se ofrece añadir otro', (tester) async {
    await _abrir(
      tester,
      tam: const Size(1400, 900),
      tutores: const [_madre, _padre],
      sinConsentimiento: false,
    );
    expect(find.byKey(const Key('anadir-tutor-detalle')), findsNothing);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('Luis Granados'), findsOneWidget);
    expect(find.text('Sin consentimiento del tutor'), findsNothing);
  });

  testWidgets('sin tutores explica que es para mayores de edad', (
    tester,
  ) async {
    await _abrir(tester, tam: const Size(1400, 900), tutores: const []);
    expect(find.textContaining('Sin tutor'), findsOneWidget);
    expect(find.byKey(const Key('anadir-tutor-detalle')), findsOneWidget);
    expect(find.byKey(const Key('reenviar-todas-detalle')), findsNothing);
  });
}
