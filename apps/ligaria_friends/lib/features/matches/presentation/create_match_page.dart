import 'package:flutter/material.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/theme/ligaria_theme.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/formato.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/botones.dart';
import '../../../core/widgets/entradas.dart';
import '../../../core/widgets/hoja_filtros.dart';
import '../../../core/widgets/partido_widgets.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/comunidad_store.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import 'match_detail_page.dart';

/// Asistente de creación de partido en cinco pasos cortos.
class CreateMatchPage extends StatefulWidget {
  const CreateMatchPage({super.key});
  @override
  State<CreateMatchPage> createState() => _CreateMatchPageState();
}

class _CreateMatchPageState extends State<CreateMatchPage> {
  static const _titulos = ['¿A qué jugáis?', '¿Cuándo?', '¿Dónde?', 'Los detalles.', 'Revisa y publica.'];

  final _b = BorradorPartido();
  final _titulo = TextEditingController();
  final _desc = TextEditingController();
  int _paso = 0;
  bool _publicando = false;

  @override
  void dispose() {
    _titulo.dispose();
    _desc.dispose();
    super.dispose();
  }

  bool get _valido => switch (_paso) {
    0 => _b.deporte != null,
    1 => _b.dia != null && _b.hora != null,
    2 => _b.club != null && _b.pista != null,
    3 => _motivoDetalles == null,
    _ => true,
  };

  bool get _esPickle => _b.deporte == Disciplina.pickleball;

  /// Mixto exige que el organizador (que ocupa una plaza) tenga género hombre o mujer.
  String? get _motivoDetalles =>
      _esPickle && _b.reglas.modalidad == ModalidadPickleball.mixto
      ? context.comunidad.motivoGeneroMixto()
      : null;

  void _siguiente() {
    if (!_valido) return;
    FocusScope.of(context).unfocus();
    setState(() => _paso++);
  }

  void _atras() {
    if (_paso == 0) {
      Navigator.of(context).maybePop();
    } else {
      setState(() => _paso--);
    }
  }

  Future<void> _publicar() async {
    _b
      ..titulo = _titulo.text
      ..descripcion = _desc.text;
    setState(() => _publicando = true);
    final messenger = ScaffoldMessenger.of(context);
    final p = await context.comunidadAccion.crear(_b);
    if (!mounted) return;
    messenger.showSnackBar(const SnackBar(content: Text('Partido publicado. Tu comunidad ya puede apuntarse.')));
    Rutas.reemplazar<void>(context, MatchDetailPage(partidoId: p.id));
  }

  @override
  Widget build(BuildContext context) {
    final ultimo = _paso == _titulos.length - 1;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: _paso == 0 ? 'Cerrar' : 'Paso anterior',
          icon: Icon(_paso == 0 ? Icons.close : Icons.arrow_back),
          onPressed: _atras,
        ),
        title: Text('Paso ${_paso + 1} de ${_titulos.length}', style: Tipo.sobretitulo.copyWith(color: Paleta.verde)),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: Row(
            children: [
              for (var i = 0; i < _titulos.length; i++)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 2,
                    margin: EdgeInsets.only(right: i == _titulos.length - 1 ? 0 : 2),
                    color: i <= _paso ? Paleta.verde : Paleta.linea,
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: const Border(top: BorderSide(color: Paleta.linea)),
        ),
        child: SafeArea(
          top: false,
          child: MarcoPagina(
            max: 720,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: PrimaryButton(
                texto: ultimo ? 'Publicar partido' : 'Continuar',
                acento: ultimo,
                cargando: _publicando,
                expandido: true,
                onPressed: _valido ? (ultimo ? _publicar : _siguiente) : null,
              ),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: MarcoPagina(
          max: 720,
          child: Padding(
            padding: const EdgeInsets.only(top: 32, bottom: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_titulos[_paso], style: Tipo.titulo(44)),
                const SizedBox(height: 28),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOut,
                  child: KeyedSubtree(key: ValueKey(_paso), child: _contenido()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _contenido() => switch (_paso) {
    0 => _pasoDeporte(),
    1 => _pasoFecha(),
    2 => _pasoClub(),
    3 => _pasoDetalles(),
    _ => _pasoRevision(),
  };

  // ---- Paso 1 -----------------------------------------------------------------------------
  Widget _pasoDeporte() => Column(
    children: [
      for (final d in Disciplina.values) ...[
        SportChoiceTile(
          deporte: d,
          seleccionado: _b.deporte == d,
          onTap: () => setState(() {
            if (_b.deporte != d) {
              _b
                ..deporte = d
                ..club = null
                ..pista = null;
              _b.plazas = d == Disciplina.tenis ? 2 : 4;
              _b.reglas = const ReglasPickleball();
            }
          }),
        ),
        const SizedBox(height: 12),
      ],
    ],
  );

  // ---- Paso 2 -----------------------------------------------------------------------------
  List<DateTime> get _dias {
    final h = DateTime.now();
    return [for (var i = 0; i < 14; i++) DateTime(h.year, h.month, h.day + i)];
  }

  List<TimeOfDay> get _horas {
    final ahora = DateTime.now();
    final d = _b.dia;
    final hoy = d != null && d.year == ahora.year && d.month == ahora.month && d.day == ahora.day;
    return [
      for (var m = 8 * 60; m <= 21 * 60 + 30; m += 90)
        if (!hoy || m > ahora.hour * 60 + ahora.minute) TimeOfDay(hour: m ~/ 60, minute: m % 60),
    ];
  }

  Widget _pasoFecha() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Eyebrow('Día'),
      const SizedBox(height: 12),
      SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _dias.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final d = _dias[i];
            return InkWell(
              onTap: () => setState(() {
                _b.dia = d;
                _b.hora = null;
              }),
              child: MatchDateIndicator(fecha: d, seleccionado: _b.dia == d, ancho: 60),
            );
          },
        ),
      ),
      const SizedBox(height: 32),
      const Eyebrow('Hora'),
      const SizedBox(height: 12),
      if (_b.dia == null)
        Text('Elige primero el día.', style: Tipo.secundario)
      else if (_horas.isEmpty)
        Text('Ya no quedan franjas hoy. Prueba con otro día.', style: Tipo.secundario)
      else
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final h in _horas)
              LgFilterChip(
                texto: Formato.horaDe(h.hour, h.minute),
                seleccionado: _b.hora == h,
                onTap: () => setState(() => _b.hora = h),
              ),
          ],
        ),
    ],
  );

  // ---- Paso 3 -----------------------------------------------------------------------------
  Widget _pasoClub() {
    final clubes = [
      for (final c in context.comunidad.clubes)
        if (c.deportes.contains(_b.deporte)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Club'),
        const SizedBox(height: 4),
        for (final c in clubes)
          InkWell(
            onTap: () => setState(() {
              _b.club = c;
              _b.pista = null;
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.linea))),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.nombre, style: Tipo.titulo(22)),
                        const SizedBox(height: 4),
                        Text('${c.localidad} · ${Formato.precio(c.precio)} por jugador', style: Tipo.secundario),
                      ],
                    ),
                  ),
                  Icon(_b.club == c ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      color: _b.club == c ? Paleta.verde : Paleta.grisTexto, size: 20),
                ],
              ),
            ),
          ),
        if (_b.club != null) ...[
          const SizedBox(height: 28),
          const Eyebrow('Pista'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _b.club!.pistas)
                LgFilterChip(texto: p, seleccionado: _b.pista == p, onTap: () => setState(() => _b.pista = p)),
            ],
          ),
        ],
      ],
    );
  }

  // ---- Paso 4 -----------------------------------------------------------------------------
  Widget _pasoDetalles() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SliderGroup(
        titulo: 'Nivel',
        valorTexto: '${Formato.nivel(_b.nivel.start)} – ${Formato.nivel(_b.nivel.end)}',
        slider: RangeSlider(
          values: _b.nivel,
          min: 1,
          max: 7,
          divisions: 12,
          labels: RangeLabels(Formato.nivel(_b.nivel.start), Formato.nivel(_b.nivel.end)),
          onChanged: (v) => setState(() => _b.nivel = v),
        ),
      ),
      if (_esPickle) ..._reglasPickleball() else
      OptionGroup<int>(
        titulo: 'Plazas totales',
        opciones: const {2: '2 jugadores', 3: '3 jugadores', 4: '4 jugadores'},
        seleccionadas: {_b.plazas},
        onToggle: (v) => setState(() => _b.plazas = v),
      ),
      OptionGroup<ModoPartido>(
        titulo: _esPickle ? 'Tipo' : 'Modalidad',
        opciones: const {ModoPartido.amistoso: 'Amistoso', ModoPartido.competitivo: 'Competitivo'},
        seleccionadas: {_b.modo},
        onToggle: (v) => setState(() => _b.modo = v),
      ),
    ],
  );

  /// Reglas mínimas del pickleball (reglamento RFET 2026): modalidad, puntos, juegos y sistema.
  List<Widget> _reglasPickleball() {
    final r = _b.reglas;
    final motivo = _motivoDetalles;
    return [
      OptionGroup<ModalidadPickleball>(
        titulo: 'Modalidad',
        opciones: const {
          ModalidadPickleball.individual: 'Individual (2)',
          ModalidadPickleball.dobles: 'Dobles (4)',
          ModalidadPickleball.mixto: 'Mixto (4)',
        },
        seleccionadas: {r.modalidad},
        onToggle: (v) => setState(() => _b.reglas = r.copyWith(modalidad: v)),
      ),
      if (r.modalidad == ModalidadPickleball.mixto)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            motivo ??
                'Cada equipo lleva un hombre y una mujer: 2 plazas para cada género.',
            style: Tipo.secundario.copyWith(
              fontSize: 13,
              color: motivo == null ? null : Colors.red.shade700,
            ),
          ),
        ),
      OptionGroup<int>(
        titulo: 'Puntos por juego',
        opciones: {for (final p in ReglasPickleball.puntosPermitidos) p: '$p'},
        seleccionadas: {r.puntosJuego},
        onToggle: (v) => setState(() => _b.reglas = r.copyWith(puntosJuego: v)),
      ),
      OptionGroup<int>(
        titulo: 'Juegos',
        opciones: const {1: 'Uno', 3: 'Mejor de 3', 5: 'Mejor de 5'},
        seleccionadas: {r.juegos},
        onToggle: (v) => setState(() => _b.reglas = r.copyWith(juegos: v)),
      ),
      OptionGroup<SistemaPuntuacion>(
        titulo: 'Puntuación',
        opciones: const {
          SistemaPuntuacion.clasico: 'Clásica',
          SistemaPuntuacion.porJugada: 'Por jugada',
        },
        seleccionadas: {r.sistema},
        onToggle: (v) => setState(() => _b.reglas = r.copyWith(sistema: v)),
      ),
    ];
  }

  // ---- Paso 5 -----------------------------------------------------------------------------
  Widget _pasoRevision() {
    final h = _b.hora!;
    final inicio = DateTime(_b.dia!.year, _b.dia!.month, _b.dia!.day, h.hour, h.minute);
    Widget fila(String k, String v) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.linea))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Eyebrow(k)),
          Expanded(child: Text(v, style: Tipo.cuerpoMedio)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _titulo,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Nombre del partido (opcional)', counterText: ''),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _desc,
          maxLines: 3,
          maxLength: 240,
          decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
        ),
        const SizedBox(height: 20),
        fila('Deporte', Formato.deporte(_b.deporte!)),
        fila('Cuándo', '${Formato.fechaLarga(inicio)}, ${Formato.hora(inicio)}'),
        fila('Dónde', '${_b.club!.nombre} · ${_b.pista}'),
        fila('Nivel', '${Formato.nivel(_b.nivel.start)} – ${Formato.nivel(_b.nivel.end)}'),
        if (_esPickle) ...[
          fila('Modalidad', _b.reglas.nombreModalidad),
          fila('Juego', _b.reglas.nombreFormato),
          fila('Puntuación', _b.reglas.nombreSistema),
          fila('Plazas', '${_b.reglas.modalidad.plazas} (tú incluido)'),
        ] else
          fila('Plazas', '${_b.plazas} (tú incluido)'),
        fila('Tipo', _b.modo == ModoPartido.amistoso ? 'Amistoso' : 'Competitivo'),
        fila('Precio', '${Formato.precio(_b.club!.precio)} por jugador'),
        Container(
          margin: const EdgeInsets.only(top: 20),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: Paleta.linea),
            borderRadius: BorderRadius.circular(radioEditorial),
          ),
          child: Text(
            'Tu plaza queda reservada. Avisaremos a tu comunidad cuando se publique.',
            style: Tipo.secundario.copyWith(fontSize: 13),
          ),
        ),
      ],
    );
  }
}
