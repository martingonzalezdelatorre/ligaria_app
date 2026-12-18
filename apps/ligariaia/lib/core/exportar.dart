import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart'
    show BuildContext, ScaffoldMessenger, SnackBar, Text;
import 'idioma.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Un evento del calendario exportable a .ics.
class EventoIcs {
  const EventoIcs({
    required this.uid,
    required this.inicio,
    required this.titulo,
    this.duracionMin = 60,
    this.lugar,
    this.descripcion,
  });
  final String uid, titulo;
  final DateTime inicio;
  final int duracionMin;
  final String? lugar, descripcion;
}

String _dos(int n) => n.toString().padLeft(2, '0');
String _utc(DateTime d) {
  final u = d.toUtc();
  return '${u.year}${_dos(u.month)}${_dos(u.day)}T${_dos(u.hour)}${_dos(u.minute)}${_dos(u.second)}Z';
}

/// Escapa un texto según RFC 5545.
String _esc(String s) => s
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll(RegExp(r'\r?\n'), r'\n');

/// Pliega una línea a 75 octetos (RFC 5545 §3.1).
String _plegar(String linea) {
  if (utf8.encode(linea).length <= 75) return linea;
  final partes = <String>[];
  final actual = StringBuffer();
  var bytes = 0;
  for (final r in linea.runes) {
    final ch = String.fromCharCode(r);
    final b = utf8.encode(ch).length;
    if (bytes + b > (partes.isEmpty ? 75 : 74)) {
      partes.add(actual.toString());
      actual.clear();
      bytes = 0;
    }
    actual.write(ch);
    bytes += b;
  }
  partes.add(actual.toString());
  return partes.join('\r\n ');
}

/// Texto iCalendar (.ics) con los eventos dados.
String generarIcs(
  List<EventoIcs> eventos, {
  String nombre = 'Ligaria IA',
  DateTime? ahora,
}) {
  final sello = _utc(ahora ?? DateTime.now());
  final l = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Ligaria IA//Calendario//ES',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'X-WR-CALNAME:${_esc(nombre)}',
  ];
  for (final e in eventos) {
    final fin = e.inicio.add(Duration(minutes: e.duracionMin));
    l.addAll([
      'BEGIN:VEVENT',
      'UID:${e.uid}@ligaria',
      'DTSTAMP:$sello',
      'DTSTART:${_utc(e.inicio)}',
      'DTEND:${_utc(fin)}',
      'SUMMARY:${_esc(e.titulo)}',
      if (e.lugar != null && e.lugar!.isNotEmpty)
        'LOCATION:${_esc(e.lugar!)}',
      if (e.descripcion != null && e.descripcion!.isNotEmpty)
        'DESCRIPTION:${_esc(e.descripcion!)}',
      'END:VEVENT',
    ]);
  }
  l.add('END:VCALENDAR');
  return '${l.map(_plegar).join('\r\n')}\r\n';
}

/// CSV con «;» (Excel en español) y BOM UTF-8. Neutraliza fórmulas (=, +, -, @).
String generarCsv(List<String> cabecera, List<List<Object?>> filas) {
  String celda(Object? v) {
    var s = v == null ? '' : '$v';
    if (v is String && RegExp(r'^[=+\-@\t\r]').hasMatch(s)) s = "'$s";
    return RegExp(r'[";\r\n]').hasMatch(s)
        ? '"${s.replaceAll('"', '""')}"'
        : s;
  }

  final lineas = [cabecera, ...filas].map((f) => f.map(celda).join(';'));
  return '\u{FEFF}${lineas.join('\r\n')}\r\n';
}

/// Guarda un archivo de texto en el dispositivo (diálogo «Guardar como», o descarga en la web).
/// Se sustituye en los tests. Devuelve false si el usuario cancela.
final guardarArchivoProvider =
    Provider<
      Future<bool> Function(String nombre, String contenido, String mime)
    >(
      (_) => (nombre, contenido, mime) async {
        final r = await FilePicker.saveFile(
          fileName: nombre,
          bytes: Uint8List.fromList(utf8.encode(contenido)),
          mimeType: mime,
        );
        // En la web no hay ruta: la descarga se lanza sin devolver Uri.
        return kIsWeb || r != null;
      },
    );

/// Guarda [contenido] y avisa del resultado. [vacio] evita crear archivos sin datos.
Future<void> exportarArchivo(
  BuildContext context, {
  required String nombre,
  required String contenido,
  required String mime,
  bool vacio = false,
}) async {
  final l = context.l10n;
  final mensajero = ScaffoldMessenger.of(context);
  if (vacio) {
    mensajero.showSnackBar(SnackBar(content: Text(l.exportacionVacia)));
    return;
  }
  final guardar = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(guardarArchivoProvider);
  try {
    if (await guardar(nombre, contenido, mime)) {
      mensajero.showSnackBar(SnackBar(content: Text(l.exportacionHecha)));
    }
  } catch (e) {
    mensajero.showSnackBar(SnackBar(content: Text('$e')));
  }
}
