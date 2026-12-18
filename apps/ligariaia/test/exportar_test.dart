import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/exportar.dart';

void main() {
  test('generarCsv usa «;», BOM, comillas y neutraliza fórmulas', () {
    final csv = generarCsv(
      ['Nombre', 'Nota'],
      [
        ['Ana; María', 'dijo "hola"'],
        ['=SUMA(A1)', 3],
        [null, '+1'],
      ],
    );
    expect(csv.startsWith('\u{FEFF}Nombre;Nota\r\n'), isTrue);
    expect(csv, contains('"Ana; María";"dijo ""hola"""\r\n'));
    expect(csv, contains("'=SUMA(A1);3\r\n"));
    expect(csv, contains(";'+1\r\n"));
  });

  test('generarIcs escapa texto, pliega líneas y calcula el fin en UTC', () {
    final ics = generarIcs(
      [
        EventoIcs(
          uid: 'partido-1',
          inicio: DateTime.utc(2026, 3, 7, 10, 30),
          duracionMin: 90,
          titulo: 'Club A, B – Club C',
          lugar: 'Pista 1; Sede',
          descripcion: 'x' * 120,
        ),
      ],
      ahora: DateTime.utc(2026, 1, 1),
    );
    expect(ics, startsWith('BEGIN:VCALENDAR\r\n'));
    expect(ics, endsWith('END:VCALENDAR\r\n'));
    expect(ics, contains('UID:partido-1@ligaria\r\n'));
    expect(ics, contains('DTSTART:20260307T103000Z\r\n'));
    expect(ics, contains('DTEND:20260307T120000Z\r\n'));
    expect(ics, contains(r'SUMMARY:Club A\, B – Club C'));
    expect(ics, contains(r'LOCATION:Pista 1\; Sede'));
    for (final l in ics.split('\r\n')) {
      expect(l.length <= 76, isTrue, reason: l);
    }
  });
}
