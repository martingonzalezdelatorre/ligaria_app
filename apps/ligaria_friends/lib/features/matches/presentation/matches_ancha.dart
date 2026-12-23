import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/ancho.dart';
import '../../../core/widgets/estados.dart';
import '../../community/application/comunidad_store.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import 'create_match_page.dart';
import '../../../core/routing/rutas.dart';
import '../../shell/marco_escritorio.dart';

const nivelesPartido = {
  NivelBanda.iniciacion: 'Iniciación',
  NivelBanda.intermedio: 'Intermedio',
  NivelBanda.avanzado: 'Avanzado',
};

/// Partidos: días a la vista, filtros desplegables y tarjetas en rejilla.
class MatchesAncha extends StatefulWidget {
  const MatchesAncha({super.key});

  @override
  State<MatchesAncha> createState() => _MatchesAnchaState();
}

class _MatchesAnchaState extends State<MatchesAncha> {
  final _texto = TextEditingController();
  DateTime? _dia;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _limpiar(ComunidadStore s) {
    _texto.clear();
    setState(() => _dia = null);
    s.filtrarPartidos(const FiltrosPartidos());
  }

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final f = s.filtrosPartidos;
    final q = _texto.text.trim().toLowerCase();
    // Todo lo que pasa los filtros; el día se aplica después para poder contar por días.
    final base = [
      for (final p in s.partidosFiltrados)
        if (q.isEmpty || '${p.titulo} ${p.club} ${p.localidad}'.toLowerCase().contains(q)) p,
    ];
    final lista = [
      for (final p in base)
        if (_dia == null || DateUtils.isSameDay(p.inicio, _dia)) p,
    ];
    final hoy = DateUtils.dateOnly(DateTime.now());
    final dias = FilaDeslizable(
      children: [
        _Dia(
          texto: 'Todos',
          numero: base.length,
          activo: _dia == null,
          hay: true,
          semantica: 'Todos los días, ${base.length} partidos',
          onTap: () => setState(() => _dia = null),
        ),
        for (var i = 0; i < 6; i++)
          if (DateUtils.addDaysToDate(hoy, i) case final d)
            _Dia(
              texto: Formato.diaBreve(d),
              numero: d.day,
              activo: DateUtils.isSameDay(d, _dia),
              hay: base.any((p) => DateUtils.isSameDay(p.inicio, d)),
              semantica: Formato.fechaLarga(d),
              onTap: () => setState(() => _dia = d),
            ),
      ],
    );
    final filtros = FilaDeslizable(
      children: [
        FiltroAncho<Disciplina?>(
          nombre: 'Deporte',
          opciones: {null: 'Todos los deportes', for (final d in Disciplina.values) d: Formato.deporte(d)},
          valor: f.deporte,
          onChanged: (v) => s.filtrarPartidos(f.copyWith(deporte: v)),
        ),
        FiltroAncho<String?>(
          nombre: 'Zona',
          opciones: {null: 'Todas las zonas', for (final l in s.localidadesPartidos) l: l},
          valor: f.localidad,
          onChanged: (v) => s.filtrarPartidos(f.copyWith(localidad: v)),
        ),
        FiltroAncho<NivelBanda>(
          nombre: 'Nivel',
          opciones: const {NivelBanda.cualquiera: 'Cualquier nivel', ...nivelesPartido},
          valor: f.nivel,
          onChanged: (v) => s.filtrarPartidos(f.copyWith(nivel: v)),
        ),
        FiltroAncho<bool>(
          nombre: 'Plazas',
          opciones: const {false: 'Con o sin plazas', true: 'Con plazas libres'},
          valor: f.soloConPlazas,
          onChanged: (v) => s.filtrarPartidos(f.copyWith(soloConPlazas: v)),
        ),
        if (f.activos > 0 || _dia != null || q.isNotEmpty) EnlaceAncho(T.limpiar, onTap: () => _limpiar(s)),
      ],
    );
    return PaginaAncha(
      key: const PageStorageKey('partidos-ancha'),
      separacion: 40,
      children: [
        CabeceraAncha(
          titulo: 'Partidos',
          detalle: lista.length == 1 ? '1 partido' : '${lista.length} partidos',
          lado: BuscadorAncho(pista: 'Partido, club o zona', controller: _texto, onChanged: (_) => setState(() {})),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [dias, const SizedBox(height: 20), filtros],
        ),
        if (lista.isEmpty)
          EmptyState(
            titulo: 'No hay partidos con esos filtros.',
            texto: 'Prueba otro día, quita algún filtro o crea tú el partido.',
            icono: Icons.event_busy_outlined,
            accion: 'Quitar filtros',
            onAccion: () => _limpiar(s),
          )
        else
          RejillaAncha(
            minimo: 300,
            children: [
              for (final p in lista)
                TarjetaPartido(
                  partido: p,
                  jugadores: s.jugadoresDe(p),
                  inscrito: s.inscrito(p),
                  onTap: () => Acciones.verPartido(context, p.id),
                ),
            ],
          ),
        const SizedBox.shrink(),
        BandaAncha(
          titulo: '¿No encuentras hueco?',
          texto: 'Crea tu partido y se apuntará gente de tu comunidad.',
          accion: BotonAncho(
            T.crearPartido,
            onPressed: () => Rutas.abrir<void>(context, const CreateMatchPage(), destino: Destino.crear),
          ),
        ),
      ],
    );
  }
}

class _Dia extends StatelessWidget {
  const _Dia({
    required this.texto,
    required this.numero,
    required this.activo,
    required this.hay,
    required this.semantica,
    required this.onTap,
  });
  final String texto, semantica;
  final int numero;

  /// [hay]: si ese día tiene partidos; si no, se ve atenuado.
  final bool activo, hay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = activo ? Colors.white : (hay ? Ancho.tinta : Ancho.gris);
    return Semantics(
      button: true,
      selected: activo,
      label: hay ? semantica : '$semantica, sin partidos',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: activo ? Paleta.verde : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: activo ? Paleta.verde : (hay ? Ancho.borde : Ancho.linea)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 66,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(texto, style: Ancho.texto(13, color: color, alto: 1.25)),
                Text(
                  '$numero',
                  style: Ancho.texto(19, peso: hay ? FontWeight.w700 : FontWeight.w400, color: color, alto: 1.25),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
