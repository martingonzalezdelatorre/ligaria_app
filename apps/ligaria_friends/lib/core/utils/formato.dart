import '../../features/community/domain/modelos.dart';

/// Formatos de fecha y número sin depender de la inicialización de `intl` (textos en castellano).
abstract final class Formato {
  static const _dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
  static const _diasLargos = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
  static const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  static const _mesesLargos = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre',
    'noviembre', 'diciembre',
  ];

  static String diaCorto(DateTime d) => _dias[d.weekday - 1];
  static String mesCorto(DateTime d) => _meses[d.month - 1];
  static String hora(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  static String horaDe(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  /// «sábado 14 de marzo».
  static String fechaLarga(DateTime d) =>
      '${_diasLargos[d.weekday - 1]} ${d.day} de ${_mesesLargos[d.month - 1]}';

  /// «Hoy», «Mañana» o «sáb 14 mar».
  static String fechaRelativa(DateTime d, [DateTime? ahora]) {
    final n = ahora ?? DateTime.now();
    final dias = DateTime(d.year, d.month, d.day).difference(DateTime(n.year, n.month, n.day)).inDays;
    if (dias == 0) return 'Hoy';
    if (dias == 1) return 'Mañana';
    return '${diaCorto(d)} ${d.day} ${mesCorto(d)}';
  }

  /// «Hoy», «Mié», «Sáb»: para las fichas de fecha.
  static String diaBreve(DateTime d, [DateTime? ahora]) =>
      fechaRelativa(d, ahora) == 'Hoy' ? 'Hoy' : _mayuscula(diaCorto(d));

  /// «Hoy a las 19:30» o «Sábado 26 de diciembre a las 10:00».
  static String cuando(DateTime d) {
    final r = fechaRelativa(d);
    return '${r == 'Hoy' || r == 'Mañana' ? r : _mayuscula(fechaLarga(d))} a las ${hora(d)}';
  }

  static String _mayuscula(String s) => s[0].toUpperCase() + s.substring(1);

  static String nivelDe(Partido p) => 'Nivel ${nivel(p.nivelMin)} a ${nivel(p.nivelMax)}';

  static String distancia(double km) =>
      km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1).replaceAll('.', ',')} km';

  static String nivel(double n) => n.toStringAsFixed(1).replaceAll('.', ',');

  static String nivelNombre(double n) => n < 3 ? 'Iniciación' : (n < 5 ? 'Intermedio' : 'Avanzado');

  static String precio(double p) =>
      '${p == p.roundToDouble() ? p.toStringAsFixed(0) : p.toStringAsFixed(2).replaceAll('.', ',')} €';

  static String hace(Duration d) {
    if (d.inMinutes < 1) return 'Ahora';
    if (d.inMinutes < 60) return 'Hace ${d.inMinutes} min';
    if (d.inHours < 24) return 'Hace ${d.inHours} h';
    return d.inDays == 1 ? 'Ayer' : 'Hace ${d.inDays} días';
  }

  static String deporte(Disciplina d) => switch (d) {
    Disciplina.padel => 'Pádel',
    Disciplina.tenis => 'Tenis',
    Disciplina.pickleball => 'Pickleball',
  };

  static String plazas(int libres) => switch (libres) {
    <= 0 => 'Completo',
    1 => '1 plaza libre',
    _ => '$libres plazas libres',
  };
}
