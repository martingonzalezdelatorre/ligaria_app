import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_inscripcion/ligaria_inscripcion.dart';

// Documentos y cuentas de PRUEBA (ficticios o públicos de ejemplo).
void main() {
  group('DNI / NIE', () {
    test('letra correcta', () {
      expect(validarDniNie('12345678Z'), isTrue);
      expect(validarDniNie('12345678-z'), isTrue);
      expect(validarDniNie('X1234567L'), isTrue);
      expect(validarDniNie('Y1234567X'), isTrue);
    });
    test('letra incorrecta o formato roto', () {
      expect(validarDniNie('12345678A'), isFalse);
      expect(validarDniNie('X1234567A'), isFalse);
      expect(validarDniNie('1234567Z'), isFalse);
      expect(validarDniNie(''), isFalse);
    });
  });

  group('teléfono', () {
    test('formatos válidos', () {
      expect(validarTelefono('600 00 00 01'), isTrue);
      expect(validarTelefono('+34 600000001'), isTrue);
      expect(validarTelefono('0034700000001', soloMovil: true), isTrue);
      expect(validarTelefono('910000000'), isTrue);
    });
    test('inválidos', () {
      expect(validarTelefono('12345'), isFalse);
      expect(validarTelefono('510000000'), isFalse);
      expect(validarTelefono('910000000', soloMovil: true), isFalse);
      expect(validarTelefono('6000000011'), isFalse);
    });
  });

  group('email', () {
    test('válidos e inválidos', () {
      expect(validarEmail('a.b+c@ejemplo.test'), isTrue);
      expect(validarEmail('sin-arroba.test'), isFalse);
      expect(validarEmail('a@b'), isFalse);
      expect(validarEmail('a @b.es'), isFalse);
    });
  });

  group('IBAN', () {
    test('dígitos de control correctos', () {
      expect(validarIban('ES91 2100 0418 4502 0005 1332'), isTrue);
      expect(validarIban('GB82WEST12345698765432'), isTrue);
    });
    test('dígito de control incorrecto', () {
      expect(validarIban('ES92 2100 0418 4502 0005 1332'), isFalse);
      expect(validarIban('ES9121000418450200051331'), isFalse);
    });
    test('longitud o formato incorrectos', () {
      expect(validarIban('ES91210004184502000513'), isFalse);
      expect(validarIban(''), isFalse);
    });
  });

  group('edad', () {
    final nac = DateTime(2012, 3, 10);
    test('borde exacto de 14 años', () {
      expect(edadEn(nac, DateTime(2026, 3, 9)), 13);
      expect(edadEn(nac, DateTime(2026, 3, 10)), 14);
      expect(requiereAvisoMayorDe14(nac, DateTime(2026, 3, 9)), isFalse);
      expect(requiereAvisoMayorDe14(nac, DateTime(2026, 3, 10)), isTrue);
    });
    test('nacido el 29 de febrero', () {
      final bis = DateTime(2012, 2, 29);
      expect(edadEn(bis, DateTime(2026, 2, 28)), 13);
      expect(edadEn(bis, DateTime(2026, 3, 1)), 14);
    });
  });
}
