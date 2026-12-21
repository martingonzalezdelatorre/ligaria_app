import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:ligaria_friends/features/jugador/store/reserva_page.dart';
import 'package:ligaria_friends/features/jugador/store/store_repositorio.dart';
import 'package:ligaria_friends/core/idioma.dart';
import 'package:ligaria_friends/main.dart';

// El fondo animado no para nunca: se avanza el tiempo en vez de usar pumpAndSettle.
Future<void> _esperar(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _abrir(WidgetTester t, Widget pagina) async {
  await t.pumpWidget(
    MaterialApp(
      theme: temaClaro(acento: acentoFriends),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      locale: const Locale('es'),
      home: pagina,
    ),
  );
  await _esperar(t);
}

void main() {
  testWidgets('al reservar, el turno queda ocupado y al cancelar desaparece', (
    t,
  ) async {
    final repo = StoreDemo();
    final pista = (await repo.pistas('c2')).first;
    await _abrir(t, ReservaPage(pista: pista, repo: repo));
    // Mañana, para que ningún turno haya pasado ya.
    await t.tap(find.byType(ChoiceChip).at(1));
    await _esperar(t);

    final turno = find.widgetWithText(OutlinedButton, '10:00');
    await t.tap(turno);
    await _esperar(t);
    await t.tap(find.widgetWithText(FilledButton, 'Reservar'));
    await _esperar(t);
    expect(t.widget<OutlinedButton>(turno).onPressed, isNull);

    await _abrir(t, MisReservasPage(key: UniqueKey(), repo: repo));
    await t.tap(find.byTooltip('Cancelar'));
    await _esperar(t);
    await t.tap(find.widgetWithText(FilledButton, 'Cancelar reserva'));
    await _esperar(t);
    expect(find.byTooltip('Cancelar'), findsNothing);
  });
}
