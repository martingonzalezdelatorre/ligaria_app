import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/features/home/navegador_contenido.dart';

/// Menú de mentira a la izquierda y, a la derecha, la zona de contenido con su navegador interno,
/// como en la pantalla ancha de la app.
Widget _app(GlobalKey<NavigatorState> clave, {String id = 'a'}) => MaterialApp(
  home: Scaffold(
    body: Row(
      children: [
        const SizedBox(width: 120, child: Text('MENU')),
        Expanded(
          child: NavegadorContenido(
            claveNavegador: clave,
            idPagina: id,
            inicio: Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const Key('abrir'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('Detalle')),
                        body: const Text('contenido del detalle'),
                      ),
                    ),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets(
    'una pantalla abierta desde el contenido deja el menú a la vista',
    (tester) async {
      final clave = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(clave));

      await tester.tap(find.byKey(const Key('abrir')));
      await tester.pumpAndSettle();
      expect(find.text('contenido del detalle'), findsOneWidget);
      expect(find.text('MENU'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('contenido del detalle'), findsNothing);
      expect(find.text('MENU'), findsOneWidget);
      expect(find.byKey(const Key('abrir')), findsOneWidget);
    },
  );

  testWidgets('cambiar de página raíz (otra área) descarta lo abierto encima', (
    tester,
  ) async {
    final clave = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(clave));
    await tester.tap(find.byKey(const Key('abrir')));
    await tester.pumpAndSettle();
    expect(find.text('contenido del detalle'), findsOneWidget);

    await tester.pumpWidget(_app(GlobalKey<NavigatorState>(), id: 'b'));
    await tester.pumpAndSettle();
    expect(find.text('contenido del detalle'), findsNothing);
    expect(find.text('MENU'), findsOneWidget);
  });

  testWidgets('popUntil desde fuera vuelve a la raíz', (tester) async {
    final clave = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(clave));
    await tester.tap(find.byKey(const Key('abrir')));
    await tester.pumpAndSettle();

    clave.currentState!.popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    expect(find.text('contenido del detalle'), findsNothing);
    expect(find.byKey(const Key('abrir')), findsOneWidget);
  });
}
