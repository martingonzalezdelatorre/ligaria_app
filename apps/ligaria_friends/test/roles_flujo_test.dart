import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_friends/features/auth/auth_repositorio.dart';
import 'package:ligaria_friends/features/jugador/amistosos/amistosos_repositorio.dart';
import 'package:ligaria_friends/features/jugador/grupos/grupos_repositorio.dart';
import 'package:ligaria_friends/features/jugador/ligas/ligas_repositorio.dart';
import 'package:ligaria_friends/main.dart';

/// Recorrido de interfaz por rol (modo demo, sin red): visitante, jugador y cuenta Tienda.
/// El fondo aurora anima en bucle, así que `pumpAndSettle` nunca termina.
Future<void> avanzar(WidgetTester tester, [int veces = 3]) async {
  for (var i = 0; i < veces; i++) {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> arrancar(WidgetTester tester) async {
  final grupos = GruposDemo();
  final amistosos = AmistososDemo(grupos);
  await sembrarDemo(grupos, amistosos);
  await tester.pumpWidget(
    LigariaFriendsApp(
      auth: AuthDemo(),
      grupos: grupos,
      ligas: LigasDemo(),
      amistosos: amistosos,
    ),
  );
  await avanzar(tester, 1);
}

Future<void> entrar(WidgetTester tester, String email, String pass) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), pass);
  await tester.tap(find.text('Iniciar sesión'));
  await avanzar(tester);
}

Future<void> volver(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await avanzar(tester);
}

void main() {
  testWidgets('VISITANTE: solo ve el login; los campos vacíos no dejan entrar', (
    tester,
  ) async {
    await arrancar(tester);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Grupos'), findsNothing);
    expect(find.text('Productos'), findsNothing);
    await tester.tap(find.text('Iniciar sesión'));
    await avanzar(tester);
    expect(find.text('Iniciar sesión'), findsOneWidget, reason: 'sigue en el login');
    expect(tester.takeException(), isNull);
  });

  testWidgets('JUGADOR: entra, ve su grupo demo y recorre Store y Ranking', (
    tester,
  ) async {
    await arrancar(tester);
    await entrar(tester, 'demo@ligaria.es', 'demo1234');
    expect(find.text('Pádel de los viernes'), findsOneWidget);
    // Un jugador no ve nada de la gestión de tienda.
    expect(find.text('Mis productos'), findsNothing);

    await tester.tap(find.text('Store').first);
    await avanzar(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Ranking').first);
    await avanzar(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Grupos').first);
    await avanzar(tester);
    expect(find.text('Pádel de los viernes'), findsOneWidget);
  });

  testWidgets('JUGADOR: abre el grupo, Ajustes de cuenta y Mensajes', (tester) async {
    await arrancar(tester);
    await entrar(tester, 'demo@ligaria.es', 'demo1234');

    await tester.tap(find.text('Pádel de los viernes'));
    await avanzar(tester);
    expect(tester.takeException(), isNull);
    await volver(tester);
    await avanzar(tester);

    await tester.tap(find.byTooltip('Ajustes de cuenta'));
    await avanzar(tester);
    expect(tester.takeException(), isNull);
    await volver(tester);
    await avanzar(tester);

    await tester.tap(find.byTooltip('Mensajes'));
    await avanzar(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('JUGADOR: en el amistoso jugado del grupo puede autorizar el borrado', (
    tester,
  ) async {
    await arrancar(tester);
    await entrar(tester, 'demo@ligaria.es', 'demo1234');
    await tester.tap(find.text('Pádel de los viernes'));
    await avanzar(tester);
    final boton = find.text('Borrar partido');
    await tester.scrollUntilVisible(
      boton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(boton);
    await avanzar(tester);
    expect(find.text('Autorizar borrado'), findsOneWidget);
    await tester.tap(find.text('Autorizar borrado'));
    await avanzar(tester);
    await avanzar(tester);
    expect(find.textContaining('Borrado autorizado · 1/2'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('JUGADOR: cerrar sesión devuelve al login', (tester) async {
    await arrancar(tester);
    await entrar(tester, 'demo@ligaria.es', 'demo1234');
    await tester.tap(find.byTooltip('Cerrar sesión'));
    await avanzar(tester);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Pádel de los viernes'), findsNothing);
  });

  testWidgets('TIENDA: ve Productos y Pedidos, nunca Grupos/Store/Ranking', (
    tester,
  ) async {
    await arrancar(tester);
    await entrar(tester, 'tienda@ligaria.es', 'tienda1234');
    expect(find.text('Productos'), findsWidgets);
    expect(find.text('Pedidos'), findsWidgets);
    for (final prohibido in ['Grupos', 'Store', 'Ranking']) {
      expect(find.text(prohibido), findsNothing, reason: 'la tienda no ve «$prohibido»');
    }
    await tester.tap(find.text('Pedidos').first);
    await avanzar(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Productos').first);
    await avanzar(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TIENDA: cerrar sesión devuelve al login y otra cuenta entra como jugador', (
    tester,
  ) async {
    await arrancar(tester);
    await entrar(tester, 'tienda@ligaria.es', 'tienda1234');
    await tester.tap(find.byTooltip('Cerrar sesión'));
    await avanzar(tester);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    await entrar(tester, 'demo@ligaria.es', 'demo1234');
    expect(find.text('Pádel de los viernes'), findsOneWidget);
    expect(find.text('Mis productos'), findsNothing);
  });

  testWidgets('credenciales de una cuenta con la contraseña de otra no entran', (
    tester,
  ) async {
    await arrancar(tester);
    await entrar(tester, 'tienda@ligaria.es', 'demo1234');
    expect(find.text('Email o contraseña incorrectos.'), findsOneWidget);
    expect(find.text('Productos'), findsNothing);
  });
}
