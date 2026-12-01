import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/idioma.dart';
import '../../data/models.dart';

/// Selectores de las reglas de marcador, para tenis y pádel.
class CamposMarcador extends StatelessWidget {
  const CamposMarcador({
    super.key,
    required this.valor,
    required this.onCambio,
  });
  final Marcador valor;
  final ValueChanged<Marcador> onCambio;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget lista(
      Key clave,
      String etiqueta,
      int actual,
      List<int> opciones,
      ValueChanged<int> cambio,
    ) => DropdownButtonFormField<int>(
      key: clave,
      initialValue: actual,
      decoration: decoracionCampo(etiqueta, Icons.scoreboard_outlined),
      items: [
        for (final o in opciones) DropdownMenuItem(value: o, child: Text('$o')),
      ],
      onChanged: (v) => cambio(v ?? actual),
    );

    return Column(
      children: [
        lista(
          const Key('marcador-juegos'),
          l.juegosPorSet,
          valor.juegos,
          opcionesJuegos,
          (v) => onCambio((
            juegos: v,
            sets: valor.sets,
            superTiebreak: valor.superTiebreak,
          )),
        ),
        espacioCampo,
        lista(
          const Key('marcador-sets'),
          l.setsPorPartido,
          valor.sets,
          opcionesSets,
          (v) => onCambio((
            juegos: valor.juegos,
            sets: v,
            superTiebreak: v > 1 && valor.superTiebreak,
          )),
        ),
        if (valor.sets > 1)
          SwitchListTile(
            key: const Key('marcador-supertiebreak'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.superTiebreak),
            subtitle: Text(l.superTiebreakAyuda),
            value: valor.superTiebreak,
            onChanged: (v) => onCambio((
              juegos: valor.juegos,
              sets: valor.sets,
              superTiebreak: v,
            )),
          ),
      ],
    );
  }
}
