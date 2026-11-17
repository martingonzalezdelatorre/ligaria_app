// Validadores de formato. Devuelven `true` si el valor es válido. No registran ni lanzan el valor.

const _letrasDni = 'TRWAGMYFPDXBNJZSQVHLCKE';

String _compacto(String s) =>
    s.replaceAll(RegExp(r'[\s.\-]'), '').toUpperCase();

/// DNI (8 cifras + letra de control) o NIE (X/Y/Z + 7 cifras + letra de control).
bool validarDniNie(String valor) {
  final v = _compacto(valor);
  final dni = RegExp(r'^(\d{8})([A-Z])$').firstMatch(v);
  if (dni != null) {
    return _letrasDni[int.parse(dni.group(1)!) % 23] == dni.group(2);
  }
  final nie = RegExp(r'^([XYZ])(\d{7})([A-Z])$').firstMatch(v);
  if (nie != null) {
    final n = int.parse('${'XYZ'.indexOf(nie.group(1)!)}${nie.group(2)}');
    return _letrasDni[n % 23] == nie.group(3);
  }
  return false;
}

/// Pasaporte: alfanumérico de 6 a 9 caracteres (validación de formato mínima).
bool validarPasaporte(String valor) =>
    RegExp(r'^[A-Z0-9]{6,9}$').hasMatch(_compacto(valor));

/// Teléfono español de 9 cifras, con prefijo opcional +34 / 0034.
/// `soloMovil` exige que empiece por 6 o 7.
bool validarTelefono(String valor, {bool soloMovil = false}) {
  var v = valor.replaceAll(RegExp(r'[\s.\-()]'), '');
  if (v.startsWith('+34')) {
    v = v.substring(3);
  } else if (v.startsWith('0034')) {
    v = v.substring(4);
  }
  return RegExp(soloMovil ? r'^[67]\d{8}$' : r'^[6-9]\d{8}$').hasMatch(v);
}

bool validarEmail(String valor) => RegExp(
  r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$',
).hasMatch(valor.trim());

bool validarCodigoPostal(String valor) =>
    RegExp(r'^\d{5}$').hasMatch(valor.trim());

/// IBAN con dígitos de control (mod 97). Los españoles (ES) deben tener 24 caracteres.
bool validarIban(String valor) {
  final v = _compacto(valor);
  if (!RegExp(r'^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$').hasMatch(v)) return false;
  if (v.startsWith('ES') && v.length != 24) return false;
  final r = v.substring(4) + v.substring(0, 4);
  var resto = 0;
  for (final c in r.codeUnits) {
    // dígitos: 0-9; letras: A=10 … Z=35
    final n = c >= 65 ? c - 55 : c - 48;
    resto = (n >= 10 ? resto * 100 + n : resto * 10 + n) % 97;
  }
  return resto == 1;
}

/// Documento de identidad sin tipo declarado (tutores, autorizados): si tiene forma de DNI/NIE se exige la
/// letra de control correcta; si no, se acepta como pasaporte.
bool validarDocumento(String valor) {
  final v = _compacto(valor);
  final pareceDniNie = RegExp(r'^(\d{8}[A-Z]|[XYZ]\d{7}[A-Z])$').hasMatch(v);
  return pareceDniNie ? validarDniNie(v) : validarPasaporte(v);
}
