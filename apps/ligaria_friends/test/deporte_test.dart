import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_friends/core/deporte.dart';
import 'package:ligaria_friends/core/idioma.dart';
import 'package:ligaria_friends/main.dart';
import 'package:ligaria_friends/features/jugador/amistosos/amistosos_repositorio.dart';
import 'package:ligaria_friends/features/jugador/amistosos/amistosos_seccion.dart';
import 'package:ligaria_friends/features/jugador/grupos/grupos_repositorio.dart';
import 'package:ligaria_friends/features/jugador/ligas/ligas_repositorio.dart';
import 'package:ligaria_ui/ligaria_ui.dart';

void main() {
  tearDown(() => DeporteControl.instancia.value = Deporte.padel);

  testWidgets('el selector deja ver solo los amistosos del deporte elegido', (tester) async {
    final repo = AmistososDemo(GruposDemo());
    await repo.crear(deporte: Deporte.padel, local: const ['u0'], visitante: const ['u9'], setsParaGanar: 2, lugar: 'Pista de pádel');
    await tester.pumpWidget(
      MaterialApp(
        theme: temaClaro(acento: acentoFriends),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        locale: const Locale('es'),
        home: Scaffold(
          appBar: AppBar(bottom: const SelectorDeporte()),
          body: SingleChildScrollView(child: AmistososSeccion(repo: repo)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Pista de pádel'), findsOneWidget);

    await tester.tap(find.text('Pickleball'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pista de pádel'), findsNothing);

    await tester.tap(find.text('Pádel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pista de pádel'), findsOneWidget);
  });

  test('las pistas se filtran por el texto de su deporte', () {
    expect(pistaDelDeporte('Pádel', Deporte.padel), isTrue);
    expect(pistaDelDeporte('Tenis', Deporte.padel), isFalse);
    expect(pistaDelDeporte('Frontón', Deporte.tenis), isTrue);
  });
}
