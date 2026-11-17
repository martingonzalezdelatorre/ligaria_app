import 'package:flutter/material.dart';
import '../escuela/escuela_providers.dart' show parseFecha;
import 'inscripcion_controlador.dart';

/// Campos del formulario enlazados al controlador. El error se pinta en rojo; el aviso de campo
/// «recomendable» solo como ayuda (no bloquea). Los valores no se registran en ningún sitio.

InputDecoration _decoracion(InscripcionControlador c, String campo, String etiqueta, String? ayuda) {
  final m = c.mensajeDe(campo);
  final esError = m != null && c.esErrorDe(campo);
  return InputDecoration(
    labelText: etiqueta,
    border: const OutlineInputBorder(),
    errorText: esError ? m : null,
    helperText: esError ? null : (m ?? ayuda),
    helperMaxLines: 3,
  );
}

class CampoTexto extends StatelessWidget {
  const CampoTexto({
    super.key,
    required this.c,
    required this.campo,
    required this.etiqueta,
    required this.valor,
    required this.alCambiar,
    this.teclado,
    this.lineas = 1,
    this.ayuda,
  });
  final InscripcionControlador c;
  final String campo, etiqueta;
  final String? valor, ayuda;
  final ValueChanged<String?> alCambiar;
  final TextInputType? teclado;
  final int lineas;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          key: ValueKey(campo),
          initialValue: valor,
          keyboardType: teclado,
          minLines: lineas,
          maxLines: lineas,
          decoration: _decoracion(c, campo, etiqueta, ayuda),
          onChanged: (v) {
            alCambiar(v.trim().isEmpty ? null : v);
            c.cambio();
          },
        ),
      );
}

String _fmt(DateTime? d) => d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class CampoFecha extends StatelessWidget {
  const CampoFecha({super.key, required this.c, required this.campo, required this.etiqueta, required this.valor, required this.alCambiar});
  final InscripcionControlador c;
  final String campo, etiqueta;
  final DateTime? valor;
  final ValueChanged<DateTime?> alCambiar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          key: ValueKey(campo),
          initialValue: _fmt(valor),
          keyboardType: TextInputType.datetime,
          decoration: _decoracion(c, campo, etiqueta, 'dd/mm/aaaa'),
          onChanged: (v) {
            alCambiar(parseFecha(v));
            c.cambio();
          },
        ),
      );
}

class CampoSelect<T> extends StatelessWidget {
  const CampoSelect({
    super.key,
    required this.c,
    required this.campo,
    required this.etiqueta,
    required this.valor,
    required this.opciones,
    required this.alCambiar,
  });
  final InscripcionControlador c;
  final String campo, etiqueta;
  final T? valor;
  final Map<T, String> opciones;
  final ValueChanged<T?> alCambiar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<T>(
          key: ValueKey('$campo-$valor'),
          initialValue: valor,
          isExpanded: true,
          decoration: _decoracion(c, campo, etiqueta, null),
          items: [for (final e in opciones.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) {
            alCambiar(v);
            c.cambio();
          },
        ),
      );
}

class CampoCasilla extends StatelessWidget {
  const CampoCasilla({super.key, required this.c, required this.campo, required this.titulo, required this.valor, required this.alCambiar, this.subtitulo, this.habilitada = true});
  final InscripcionControlador c;
  final String campo, titulo;
  final String? subtitulo;
  final bool valor, habilitada;
  final ValueChanged<bool> alCambiar;

  @override
  Widget build(BuildContext context) {
    final m = c.mensajeDe(campo);
    final esError = m != null && c.esErrorDe(campo);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CheckboxListTile(
        key: ValueKey(campo),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: valor,
        onChanged: habilitada
            ? (v) {
                alCambiar(v ?? false);
                c.cambio();
              }
            : null,
        title: Text(titulo),
        subtitle: subtitulo == null ? null : Text(subtitulo!),
      ),
      if (m != null)
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(m, style: TextStyle(fontSize: 12, color: esError ? Theme.of(context).colorScheme.error : null)),
        ),
    ]);
  }
}

class Seccion extends StatelessWidget {
  const Seccion(this.titulo, {super.key, this.nota});
  final String titulo;
  final String? nota;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          if (nota != null) Text(nota!, style: Theme.of(context).textTheme.bodySmall),
        ]),
      );
}
