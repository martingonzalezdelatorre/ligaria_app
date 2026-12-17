import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:ligariaia/features/home/menu_lateral.dart';

const _entradas = [
  EntradaMenu(icono: Icons.sports_tennis, titulo: 'Mi liga'),
  EntradaMenu(
    icono: Icons.school_outlined,
    titulo: 'Escuela',
    subtitulo: 'Club Tenis Norte',
  ),
];

Widget _app({
  required bool extendido,
  required ValueChanged<int> onSeleccion,
  int seleccionada = 0,
  List<AccionMenu> acciones = const [],
}) => MaterialApp(
  theme: temaClaro(),
  home: Scaffold(
    body: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuLateral(
          extendido: extendido,
          entradas: _entradas,
          seleccionada: seleccionada,
          onSeleccion: onSeleccion,
          campana: const Icon(Icons.notifications_none, key: Key('campana')),
          acciones: acciones,
        ),
        const Expanded(child: SizedBox()),
      ],
    ),
  ),
);

void main() {
  testWidgets('extendido: muestra marca, áreas con su subtítulo y acciones', (
    tester,
  ) async {
    var cuentas = 0;
    await tester.pumpWidget(
      _app(
        extendido: true,
        onSeleccion: (_) {},
        acciones: [
          AccionMenu(
            clave: const Key('menu-cuenta'),
            icono: Icons.person_rounded,
            etiqueta: 'Mi cuenta',
            detalle: 'ana@x.es',
            onTap: () => cuentas++,
          ),
        ],
      ),
    );
    expect(find.text('Ligaria'), findsOneWidget);
    expect(find.text('Mi liga'), findsOneWidget);
    expect(find.text('Escuela'), findsOneWidget);
    expect(find.text('Club Tenis Norte'), findsOneWidget);
    expect(find.byKey(const Key('campana')), findsOneWidget);
    expect(find.text('ana@x.es'), findsOneWidget);

    await tester.tap(find.byKey(const Key('menu-cuenta')));
    expect(cuentas, 1);
  });

  testWidgets('pulsar un área avisa con su posición', (tester) async {
    final elegidas = <int>[];
    await tester.pumpWidget(_app(extendido: true, onSeleccion: elegidas.add));
    await tester.tap(find.byKey(const Key('menu-area-1')));
    await tester.tap(find.byKey(const Key('menu-area-0')));
    expect(elegidas, [1, 0]);
  });

  testWidgets('solo el área seleccionada se marca como seleccionada', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(extendido: true, onSeleccion: (_) {}, seleccionada: 1),
    );
    bool marcada(String clave) =>
        tester
            .getSemantics(find.byKey(Key(clave)))
            .flagsCollection
            .isSelected ==
        Tristate.isTrue;
    expect(marcada('menu-area-1'), isTrue);
    expect(marcada('menu-area-0'), isFalse);
  });

  testWidgets('compacto: solo iconos, con el nombre completo en el tooltip', (
    tester,
  ) async {
    final elegidas = <int>[];
    await tester.pumpWidget(_app(extendido: false, onSeleccion: elegidas.add));
    expect(find.text('Mi liga'), findsNothing);
    expect(find.text('Ligaria'), findsNothing);
    expect(find.byTooltip('Escuela · Club Tenis Norte'), findsOneWidget);
    await tester.tap(find.byKey(const Key('menu-area-1')));
    expect(elegidas, [1]);
  });
}
