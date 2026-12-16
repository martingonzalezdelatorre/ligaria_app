import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/data/models.dart';
import 'package:mocktail/mocktail.dart';
import 'escuela_test.dart' show abrir, repoBase;

void main() {
  testWidgets('el listado de jugadores se filtra por categoría', (
    tester,
  ) async {
    final repo = repoBase();
    final anio = DateTime.now().year;
    when(() => repo.jugadoresOrg('esc1')).thenAnswer(
      (_) async => [
        JugadorLite(
          id: 'a',
          nombre: 'Ana',
          apellidos: 'Alevín',
          fechaNacimiento: DateTime(anio - 11),
        ),
        JugadorLite(
          id: 'b',
          nombre: 'Berta',
          apellidos: 'Cadete',
          fechaNacimiento: DateTime(anio - 15),
        ),
      ],
    );
    await abrir(tester, repo);
    await tester.tap(find.text('Jugadores y tutores'));
    await tester.pumpAndSettle();
    expect(find.text('Todos (2)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('filtro-Cadete')));
    await tester.pumpAndSettle();
    expect(find.text('Berta Cadete'), findsOneWidget);
    expect(find.text('Ana Alevín'), findsNothing);

    await tester.tap(find.byKey(const Key('filtro-todos')));
    await tester.pumpAndSettle();
    expect(find.text('Ana Alevín'), findsOneWidget);

    final buscar = find.byKey(const Key('buscar-jugador'));
    await tester.enterText(buscar, 'alevin an');
    await tester.pumpAndSettle();
    expect(find.text('Ana Alevín'), findsOneWidget);
    expect(find.text('Berta Cadete'), findsNothing);
    expect(find.text('Todos (1)'), findsOneWidget);

    await tester.enterText(buscar, 'zzz');
    await tester.pumpAndSettle();
    expect(
      find.text('Ningún jugador coincide con la búsqueda.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('borrar-busqueda')));
    await tester.pumpAndSettle();
    expect(find.text('Todos (2)'), findsOneWidget);
  });

  testWidgets('paginado, y el detalle muestra el resto de datos', (
    tester,
  ) async {
    final repo = repoBase();
    final anio = DateTime.now().year;
    when(() => repo.jugadoresOrg('esc1')).thenAnswer(
      (_) async => [
        for (var i = 1; i <= 12; i++)
          JugadorLite(
            id: 'j$i',
            nombre: 'Jugador',
            apellidos: '$i',
            fechaNacimiento: DateTime(anio - 11),
          ),
      ],
    );
    await abrir(tester, repo);
    await tester.tap(find.text('Jugadores y tutores'));
    await tester.pumpAndSettle();
    expect(find.text('Página 1 de 2'), findsOneWidget);
    expect(find.text('Jugador 11'), findsNothing);
    expect(find.textContaining('años'), findsNothing);

    await tester.tap(find.byKey(const Key('pagina-siguiente')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jugador 11'));
    await tester.pumpAndSettle();
    expect(find.textContaining('años'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Página 2 de 2'), findsOneWidget);
  });
}
