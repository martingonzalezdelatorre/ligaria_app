import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/hoja_filtros.dart';
import '../../community/application/comunidad_store.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';

/// Contenido del panel de filtros de jugadores: lo comparten el panel inferior (móvil) y la
/// columna lateral (escritorio).
class FiltrosJugadoresForm extends StatelessWidget {
  const FiltrosJugadoresForm({super.key, required this.valor, required this.onChanged});
  final FiltrosJugadores valor;
  final ValueChanged<FiltrosJugadores> onChanged;

  @override
  Widget build(BuildContext context) {
    final f = valor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OptionGroup<Disciplina>(
          titulo: 'Deporte',
          opciones: const {Disciplina.tenis: T.tenis, Disciplina.padel: T.padel, Disciplina.pickleball: T.pickleball},
          seleccionadas: {?f.deporte},
          onToggle: (d) => onChanged(f.copyWith(deporte: f.deporte == d ? null : d)),
        ),
        SliderGroup(
          titulo: 'Nivel',
          valorTexto: '${Formato.nivel(f.nivel.start)} – ${Formato.nivel(f.nivel.end)}',
          slider: RangeSlider(
            values: f.nivel,
            min: 1,
            max: 7,
            divisions: 12,
            labels: RangeLabels(Formato.nivel(f.nivel.start), Formato.nivel(f.nivel.end)),
            onChanged: (v) => onChanged(f.copyWith(nivel: v)),
          ),
        ),
        OptionGroup<Genero>(
          titulo: 'Sexo',
          opciones: const {Genero.mujer: 'Mujer', Genero.hombre: 'Hombre', Genero.otro: 'Otro'},
          seleccionadas: {?f.genero},
          onToggle: (g) => onChanged(f.copyWith(genero: f.genero == g ? null : g)),
        ),
        SliderGroup(
          titulo: 'Edad',
          valorTexto: '${f.edad.start.round()} – ${f.edad.end.round()} años',
          slider: RangeSlider(
            values: f.edad,
            min: 16,
            max: 80,
            divisions: 64,
            labels: RangeLabels('${f.edad.start.round()}', '${f.edad.end.round()}'),
            onChanged: (v) => onChanged(f.copyWith(edad: v)),
          ),
        ),
        SliderGroup(
          titulo: 'Distancia',
          valorTexto: f.distanciaMaxKm >= 50 ? 'Sin límite' : 'Hasta ${f.distanciaMaxKm.round()} km',
          slider: Slider(
            value: f.distanciaMaxKm,
            min: 1,
            max: 50,
            divisions: 49,
            label: '${f.distanciaMaxKm.round()} km',
            onChanged: (v) => onChanged(f.copyWith(distanciaMaxKm: v)),
          ),
        ),
        OptionGroup<Franja>(
          titulo: 'Disponibilidad',
          opciones: const {
            Franja.entreSemana: 'Entre semana',
            Franja.finesDeSemana: 'Fines de semana',
            Franja.mananas: 'Mañanas',
            Franja.tardes: 'Tardes',
          },
          seleccionadas: f.franjas,
          onToggle: (fr) => onChanged(
            f.copyWith(franjas: f.franjas.contains(fr) ? ({...f.franjas}..remove(fr)) : {...f.franjas, fr}),
          ),
        ),
        OptionGroup<Mano>(
          titulo: 'Mano dominante',
          opciones: const {Mano.derecha: 'Derecha', Mano.izquierda: 'Izquierda', Mano.ambidiestro: 'Ambidiestro'},
          seleccionadas: {?f.mano},
          onToggle: (m) => onChanged(f.copyWith(mano: f.mano == m ? null : m)),
        ),
      ],
    );
  }
}

/// Abre el panel inferior de filtros; aplica al pulsar «Aplicar filtros».
Future<void> mostrarFiltrosJugadores(BuildContext context) {
  final store = context.comunidadAccion;
  var borrador = store.filtros;
  return mostrarHojaFiltros<void>(
    context,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setState) => FilterBottomSheet(
        titulo: T.filtros,
        onLimpiar: () => setState(() => borrador = FiltrosJugadores.ninguno),
        onAplicar: () {
          store.filtrar(borrador);
          Navigator.of(sheet).pop();
        },
        child: FiltrosJugadoresForm(valor: borrador, onChanged: (f) => setState(() => borrador = f)),
      ),
    ),
  );
}
