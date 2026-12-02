import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_friends/features/jugador/ligas/borrado_partido.dart';
import 'package:ligaria_friends/features/jugador/ligas/confirmacion_repositorio.dart';
import 'package:ligaria_friends/l10n/app_localizations.dart';

/// Borrado autorizado de partidos con resultado y confirmación automática a las 24 horas.
Future<void> avanzar(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Widget app(Widget hijo) => MaterialApp(
  locale: const Locale('es'),
  supportedLocales: AppL10n.supportedLocales,
  localizationsDelegates: const [
    AppL10n.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: Center(child: hijo)),
);

void main() {
  late ConfirmacionDemo repo;
  setUp(() {
    repo = ConfirmacionDemo();
    ConfirmacionRepositorio.instancia = repo;
  });

  /// Tarjeta mínima que recarga el estado de la demo tras cada acción, como hacen las pantallas.
  Widget tarjeta() => StatefulBuilder(
    builder: (context, setState) {
      final c = repo.de('p1');
      return EstadoConfirmacion(
        c: c,
        onBorrar: () async {
          if (await dialogoBorradoPartido(context, c: c, amistosoId: 'p1')) {
            setState(() {});
          }
        },
      );
    },
  );

  testWidgets('el jugador autoriza el borrado: queda 1/2 y puede retirarlo', (
    tester,
  ) async {
    await tester.pumpWidget(app(tarjeta()));
    await avanzar(tester);
    expect(find.text('Borrar partido'), findsOneWidget);
    expect(find.textContaining('Borrado autorizado'), findsNothing);

    await tester.tap(find.text('Borrar partido'));
    await avanzar(tester);
    expect(find.textContaining('autorizan todos sus jugadores'), findsOneWidget);
    expect(find.text('Borrado autorizado · 0/2'), findsOneWidget);
    expect(find.text('Retirar mi autorización'), findsNothing);

    await tester.tap(find.text('Autorizar borrado'));
    await avanzar(tester);
    await avanzar(tester);
    // El partido sigue existiendo: el rival aún debe autorizar.
    expect(find.text('Borrado autorizado · 1/2'), findsOneWidget);
    expect(find.text('Borrar partido'), findsOneWidget);

    await tester.tap(find.text('Borrar partido'));
    await avanzar(tester);
    expect(find.text('Autorizar borrado'), findsNothing);
    await tester.tap(find.text('Retirar mi autorización'));
    await avanzar(tester);
    await avanzar(tester);
    expect(find.textContaining('Borrado autorizado'), findsNothing);
  });

  testWidgets('cancelar el diálogo no cambia nada', (tester) async {
    await tester.pumpWidget(app(tarjeta()));
    await avanzar(tester);
    await tester.tap(find.text('Borrar partido'));
    await avanzar(tester);
    await tester.tap(find.text('Cancelar'));
    await avanzar(tester);
    expect(find.textContaining('Borrado autorizado'), findsNothing);
    expect(await repo.autorizarBorrado(amistosoId: 'otro'), isFalse);
  });

  testWidgets('quien no juega el partido no ve el botón de borrar', (tester) async {
    await tester.pumpWidget(
      app(
        EstadoConfirmacion(
          c: const Confirmacion(
            total: 2,
            confirmados: 1,
            yoJuego: false,
            yoConfirmado: false,
          ),
          onBorrar: () {},
        ),
      ),
    );
    await avanzar(tester);
    expect(find.text('Borrar partido'), findsNothing);
  });

  testWidgets('sin confirmar se avisa de cuándo se confirmará solo', (tester) async {
    final limite = DateTime(2026, 12, 3, 18, 5);
    await tester.pumpWidget(
      app(
        EstadoConfirmacion(
          c: Confirmacion(
            total: 2,
            confirmados: 1,
            yoJuego: true,
            yoConfirmado: false,
            confirmaHasta: limite,
          ),
        ),
      ),
    );
    await avanzar(tester);
    expect(find.text('Sin confirmar · 1/2'), findsOneWidget);
    expect(
      find.text('Se confirmará solo el 03/12 18:05 si nadie lo cambia'),
      findsOneWidget,
    );
  });

  testWidgets('confirmado automáticamente: se muestra como confirmado aunque falte un jugador', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        EstadoConfirmacion(
          c: Confirmacion(
            total: 2,
            confirmados: 1,
            yoJuego: true,
            yoConfirmado: false,
            confirmadoServidor: true,
            confirmaHasta: DateTime(2026, 12, 1),
          ),
          onConfirmar: () {},
        ),
      ),
    );
    await avanzar(tester);
    expect(find.text('Resultado confirmado'), findsOneWidget);
    expect(find.text('Confirmar'), findsNothing);
    expect(find.textContaining('Se confirmará solo'), findsNothing);
  });
}
