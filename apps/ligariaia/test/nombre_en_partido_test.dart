import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/data/models.dart';

void main() {
  String de(String nombre, String apellidos) => Jugador(
    jugadorId: 'j',
    nombre: nombre,
    apellidos: apellidos,
  ).nombreEnPartido;

  test('en los partidos se muestra nombre e inicial del apellido', () {
    expect(de('Ana', 'pérez gómez'), 'Ana P.');
    expect(de('Leo', '  Gómez '), 'Leo G.');
    expect(de('Eva', ''), 'Eva');
  });
}
