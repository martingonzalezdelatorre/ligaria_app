import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../features/jugador/ligas/ligas_repositorio.dart';

/// Deporte elegido en el selector global: ligas, amistosos, ranking, estadísticas y pistas muestran solo ese.
class DeporteControl extends ValueNotifier<Deporte> {
  DeporteControl() : super(Deporte.padel);

  static final instancia = DeporteControl();
  static const _clave = 'deporte';

  Future<void> cargar() async {
    try {
      final c = (await SharedPreferences.getInstance()).getString(_clave);
      value = Deporte.values.where((d) => d.codigo == c).firstOrNull ?? value;
    } catch (_) {}
  }

  Future<void> elegir(Deporte d) async {
    value = d;
    try {
      await (await SharedPreferences.getInstance()).setString(_clave, d.codigo);
    } catch (_) {}
  }
}

/// El texto libre de una pista («Pádel», «Tenis»…) es de [d]. Las de un deporte no reconocido se muestran siempre.
bool pistaDelDeporte(String texto, Deporte d) {
  final t = texto.trim().toLowerCase().replaceAll('á', 'a');
  final conocido = Deporte.values.where((x) => x.codigo.toLowerCase() == t);
  return conocido.isEmpty || conocido.first == d;
}

/// Selector de deporte para la parte inferior de una barra de título.
class SelectorDeporte extends StatelessWidget implements PreferredSizeWidget {
  const SelectorDeporte({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Center(
      child: ValueListenableBuilder<Deporte>(
        valueListenable: DeporteControl.instancia,
        builder: (context, actual, _) => SegmentedButton<Deporte>(
          key: const Key('selector-deporte'),
          showSelectedIcon: false,
          segments: [
            for (final d in Deporte.values)
              ButtonSegment(value: d, label: Text(d.etiqueta)),
          ],
          selected: {actual},
          onSelectionChanged: (s) => DeporteControl.instancia.elegir(s.first),
        ),
      ),
    ),
  );
}
