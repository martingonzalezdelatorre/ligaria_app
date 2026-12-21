import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../../core/idioma.dart';

/// Registra un no presentado o un abandono. Devuelve la incidencia y los juegos disputados (solo en abandonos).
class DialogoIncidencia extends StatefulWidget {
  const DialogoIncidencia({
    super.key,
    required this.localNombre,
    required this.visitanteNombre,
    required this.setsParaGanar,
  });
  final String localNombre, visitanteNombre;
  final int setsParaGanar;
  @override
  State<DialogoIncidencia> createState() => _DialogoIncidenciaState();
}

class _DialogoIncidenciaState extends State<DialogoIncidencia> {
  String _tipo = 'INCOMPARECENCIA';
  String? _ausente;
  bool _justificada = false;
  final _juegos = [(TextEditingController(), TextEditingController())];

  bool get _abandono => _tipo == 'ABANDONO';

  @override
  void dispose() {
    for (final (a, b) in _juegos) {
      a.dispose();
      b.dispose();
    }
    super.dispose();
  }

  void _guardar() {
    final juegos = <List<int>>[];
    if (_abandono) {
      for (final (a, b) in _juegos) {
        if (a.text.trim().isEmpty && b.text.trim().isEmpty) continue;
        final x = int.tryParse(a.text.trim()), y = int.tryParse(b.text.trim());
        if (x == null || y == null) {
          avisar(context, context.l10n.rellenaJuegos);
          return;
        }
        juegos.add([x, y]);
      }
    }
    Navigator.pop(context, (
      (tipo: _tipo, ausente: _ausente!, justificada: _justificada),
      juegos,
    ));
  }

  Widget _opciones(
    Map<String, String> valores,
    String? actual,
    void Function(String) alElegir,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final e in valores.entries)
        ChoiceChip(
          label: Text(e.value),
          selected: e.key == actual,
          onSelected: (_) => setState(() => alElegir(e.key)),
        ),
    ],
  );

  Widget _campo(TextEditingController c) => SizedBox(
    width: 64,
    child: CampoTexto(
      controller: c,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      decoration: const InputDecoration(isDense: true),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.incidencia),
    content: SizedBox(
      width: 380,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _opciones(
              {
                'INCOMPARECENCIA': context.l10n.incomparecencia,
                'ABANDONO': context.l10n.abandono,
              },
              _tipo,
              (v) => _tipo = v,
            ),
            const SizedBox(height: 16),
            Text(context.l10n.quienFalto),
            const SizedBox(height: 8),
            _opciones(
              {
                'LOCAL': widget.localNombre,
                'VISITANTE': widget.visitanteNombre,
              },
              _ausente,
              (v) => _ausente = v,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.l10n.causaJustificada),
              value: _justificada,
              onChanged: (v) => setState(() => _justificada = v),
            ),
            if (_abandono) ...[
              Text(context.l10n.marcadorAlAbandonar),
              Text(
                '${widget.localNombre} - ${widget.visitanteNombre}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (var i = 0; i < _juegos.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Text(context.l10n.setN(i + 1)),
                      const SizedBox(width: 12),
                      _campo(_juegos[i].$1),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('-'),
                      ),
                      _campo(_juegos[i].$2),
                    ],
                  ),
                ),
              if (_juegos.length < widget.setsParaGanar * 2 - 1)
                TextButton.icon(
                  onPressed: () => setState(
                    () => _juegos.add((
                      TextEditingController(),
                      TextEditingController(),
                    )),
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.anadirSet),
                ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancelar),
      ),
      FilledButton(
        onPressed: _ausente == null ? null : _guardar,
        child: Text(context.l10n.guardar),
      ),
    ],
  );
}
