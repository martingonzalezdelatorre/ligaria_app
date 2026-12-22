import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_ui/ligaria_ui.dart';

void main() {
  test('por defecto el tema claro sigue en salvia (Ligaria Friends)', () {
    final t = temaClaro();
    expect(t.colorScheme.primary, primarioClaro);
    expect(t.scaffoldBackgroundColor, fondoClaro);
    expect(t.extension<Marca>()!.paleta.plana, isFalse);
  });

  test('la paleta azul solo cambia la app que la pide (Ligaria IA)', () {
    final t = temaClaro(paleta: PaletaClara.azul);
    expect(t.colorScheme.primary, PaletaClara.azul.primario);
    expect(t.scaffoldBackgroundColor, PaletaClara.azul.fondo);
    expect(t.extension<Marca>()!.paleta.plana, isTrue);
  });
}
