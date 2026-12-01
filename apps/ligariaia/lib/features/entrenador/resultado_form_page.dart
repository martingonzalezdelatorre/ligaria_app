import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets.dart';
import '../../data/liga_repository.dart';
import '../../data/models.dart';
import 'entrenador_providers.dart';

/// Formulario rápido de resultado: una sola pantalla con scroll y un botón fijo para enviar.
/// Hace `pop(true)` al enviar con éxito.
class ResultadoFormPage extends ConsumerWidget {
  const ResultadoFormPage({super.key, required this.encuentro});
  final EncuentroVista encuentro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clave = (encuentro.id, encuentro.localId, encuentro.visitanteId);
    final datos = ref.watch(datosFormularioProvider(clave));
    final reglas = ref.watch(reglasMarcadorProvider(encuentro.ligaId));
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.jornadaN(encuentro.jornada))),
      body: AsyncView<DatosFormulario>(
        value: reglas.isLoading ? const AsyncValue.loading() : datos,
        onRetry: () => ref.invalidate(datosFormularioProvider(clave)),
        builder: (d) =>
            _Cuerpo(encuentro: encuentro, datos: d, reglas: reglas.value),
      ),
    );
  }
}

class _SetCtl {
  _SetCtl([int? l, int? v])
    : local = TextEditingController(text: l?.toString() ?? ''),
      visitante = TextEditingController(text: v?.toString() ?? '');
  final TextEditingController local, visitante;
  int? get l => int.tryParse(local.text.trim());
  int? get v => int.tryParse(visitante.text.trim());
  bool get vacio => local.text.trim().isEmpty && visitante.text.trim().isEmpty;
  void dispose() {
    local.dispose();
    visitante.dispose();
  }
}

class _PartidoEstado {
  _PartidoEstado(this.orden, this.tipo, this.localSel, this.visSel, this.sets);
  final int orden;
  final String tipo;
  final List<String?> localSel, visSel;
  final List<_SetCtl> sets;
}

class _Cuerpo extends ConsumerStatefulWidget {
  const _Cuerpo({required this.encuentro, required this.datos, this.reglas});
  final EncuentroVista encuentro;
  final DatosFormulario datos;
  final Marcador? reglas;
  @override
  ConsumerState<_Cuerpo> createState() => _CuerpoState();
}

class _CuerpoState extends ConsumerState<_Cuerpo> {
  late final List<_PartidoEstado> _partidos;
  final Map<String, String> _nombres = {};
  bool _incomparecencia = false;
  String? _ausente; // 'local' | 'visitante'
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    final d = widget.datos;
    for (final j in [...d.local, ...d.visitante]) {
      _nombres[j.jugadorId] = j.nombreEnPartido;
    }
    _incomparecencia = d.detalle.incomparecencia != null;
    _ausente = d.detalle.incomparecencia;
    _partidos = [for (final p in d.detalle.partidos) _construir(p)];
  }

  /// Solo se rellenan los jugadores de un resultado ya registrado: la alineación la elige
  /// siempre quien anota, para no guardar por descuido una que no es.
  List<String?> _seleccion(
    int n,
    List<String> previos,
    List<String> nombresPrevios,
  ) {
    for (var k = 0; k < previos.length; k++) {
      _nombres.putIfAbsent(
        previos[k],
        () => k < nombresPrevios.length
            ? nombresPrevios[k]
            : l10nActual.jugadorGen,
      );
    }
    return [for (var k = 0; k < n; k++) k < previos.length ? previos[k] : null];
  }

  _PartidoEstado _construir(PartidoDetalle p) {
    final n = p.tipo == 'dobles' ? 2 : 1;
    final loc = _seleccion(n, p.localIds, p.local);
    final vis = _seleccion(n, p.visitanteIds, p.visitante);
    final sets = p.sets.isEmpty
        ? [_SetCtl()]
        : [for (final s in p.sets) _SetCtl(s[0], s[1])];
    return _PartidoEstado(p.orden, p.tipo, loc, vis, sets);
  }

  /// Falta alguien si hay plantilla para elegir y quedan huecos (o se repite jugador).
  bool _faltanJugadores(List<String?> sel, List<Jugador> plantilla) {
    final posibles = plantilla.length < sel.length
        ? plantilla.length
        : sel.length;
    return sel.whereType<String>().toSet().length < posibles;
  }

  @override
  void dispose() {
    for (final p in _partidos) {
      for (final s in p.sets) {
        s.dispose();
      }
    }
    super.dispose();
  }

  /// Marcador en sets del partido, calculado en vivo con los sets válidos.
  (int, int) _marcador(_PartidoEstado p) {
    var a = 0, b = 0;
    for (final s in p.sets) {
      final l = s.l, v = s.v;
      if (l == null || v == null || l == v) continue;
      l > v ? a++ : b++;
    }
    return (a, b);
  }

  Future<void> _enviar() async {
    final e = widget.encuentro;
    Map<String, dynamic> json;
    if (_incomparecencia) {
      if (_ausente == null) return avisar(context, context.l10n.indicaAusente);
      json = {
        'incomparecencia': _ausente,
        'partidos': <Map<String, dynamic>>[],
      };
    } else {
      final partidos = <Map<String, dynamic>>[];
      for (final p in _partidos) {
        final sets = <List<int>>[];
        for (final s in p.sets) {
          if (s.vacio) continue;
          final l = s.l, v = s.v;
          if (l == null || v == null || l < 0 || v < 0) {
            return avisar(context, context.l10n.completaMarcadores(p.orden));
          }
          if (l == v) {
            return avisar(context, context.l10n.marcadorEmpate(p.orden));
          }
          sets.add([l, v]);
        }
        if (sets.isEmpty) continue;
        final r = widget.reglas;
        if (r != null) {
          for (var k = 0; k < sets.length; k++) {
            if (!setValido(r, sets[k][0], sets[k][1], k + 1)) {
              return avisar(context, context.l10n.setImposible(p.orden, k + 1));
            }
          }
          if (!partidoDecidido(r, sets)) {
            return avisar(context, context.l10n.partidoSinDecidir(p.orden));
          }
        }
        if (_faltanJugadores(p.localSel, widget.datos.local) ||
            _faltanJugadores(p.visSel, widget.datos.visitante)) {
          return avisar(context, context.l10n.faltanJugadores(p.orden));
        }
        partidos.add({
          'orden': p.orden,
          'local': p.localSel.whereType<String>().toSet().toList(),
          'visitante': p.visSel.whereType<String>().toSet().toList(),
          'sets': sets,
        });
      }
      if (partidos.isEmpty) return avisar(context, context.l10n.anadeUnSet);
      json = {'incomparecencia': null, 'partidos': partidos};
    }
    setState(() => _enviando = true);
    try {
      await ref.read(ligaRepositoryProvider).registrarResultado(e.id, json);
      if (mounted) Navigator.of(context).pop(true);
    } catch (err) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, mensajeErrorEntrenador(err));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.encuentro;
    final tema = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        '${e.local}  vs  ${e.visitante}',
                        style: tema.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        fechaCorta(e.fecha),
                        style: tema.textTheme.bodySmall,
                      ),
                      if (e.confirmado)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            context.l10n.resultadoYaTiene,
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (widget.reglas case final r?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    [
                      context.l10n.marcadorResumen(r.juegos, r.sets),
                      if (r.superTiebreak) context.l10n.superTiebreak,
                    ].join(' · '),
                    style: tema.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              SwitchListTile(
                title: Text(context.l10n.incomparecencia),
                subtitle: Text(context.l10n.incomparecenciaAyuda),
                value: _incomparecencia,
                onChanged: (v) => setState(() => _incomparecencia = v),
              ),
              if (_incomparecencia)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: SegmentedButton<String>(
                    emptySelectionAllowed: true,
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 'local',
                        label: Text(
                          context.l10n.noSePresenta(e.local),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: 'visitante',
                        label: Text(
                          context.l10n.noSePresenta(e.visitante),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {?_ausente},
                    onSelectionChanged: (s) =>
                        setState(() => _ausente = s.isEmpty ? null : s.first),
                  ),
                )
              else
                for (var i = 0; i < _partidos.length; i++)
                  _tarjetaPartido(i, _partidos[i]),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _enviando ? null : _enviar,
                child: _enviando
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(context.l10n.guardarResultado),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tarjetaPartido(int i, _PartidoEstado p) {
    final e = widget.encuentro;
    final tema = Theme.of(context);
    final (a, b) = _marcador(p);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  p.tipo == 'dobles'
                      ? context.l10n.partidoTipo(p.orden, context.l10n.dobles)
                      : context.l10n.doblesOIndividualN(p.orden),
                  style: tema.textTheme.titleSmall,
                ),
                const Spacer(),
                Text(
                  context.l10n.setsAB(a, b),
                  style: tema.textTheme.titleSmall?.copyWith(
                    color: tema.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _jugadores(i, 'local', e.local, p.localSel, widget.datos.local),
            _jugadores(
              i,
              'visitante',
              e.visitante,
              p.visSel,
              widget.datos.visitante,
            ),
            const SizedBox(height: 8),
            for (var s = 0; s < p.sets.length; s++) _filaSet(i, s, p.sets[s]),
            if (p.sets.length < (widget.reglas?.sets ?? 3))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: Key('mas-set-$i'),
                  onPressed: () => setState(() => p.sets.add(_SetCtl())),
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.setMin),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _jugadores(
    int i,
    String lado,
    String equipo,
    List<String?> sel,
    List<Jugador> plantilla,
  ) {
    // Si no se puede leer la plantilla (rival) no hay desplegable: el lado queda vacío.
    if (plantilla.isEmpty && sel.every((s) => s == null)) {
      return const SizedBox.shrink();
    }
    final ids = {
      ...plantilla.map((j) => j.jugadorId),
      ...sel.whereType<String>(),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          for (var k = 0; k < sel.length; k++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: k < sel.length - 1 ? 8 : 0),
                child: DropdownButtonFormField<String>(
                  key: Key('jug-$i-$lado-$k'),
                  initialValue: sel[k],
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: sel.length == 1 ? equipo : '$equipo · J${k + 1}',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    for (final id in ids)
                      DropdownMenuItem(
                        value: id,
                        child: Text(
                          _nombres[id] ?? context.l10n.jugadorGen,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => sel[k] = v),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filaSet(int i, int s, _SetCtl c) {
    Widget campo(String clave, TextEditingController ctl) => SizedBox(
      width: 72,
      child: TextField(
        key: Key('set-$i-$s-$clave'),
        controller: ctl,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(2),
        ],
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 56, child: Text(context.l10n.setN(s + 1))),
          campo('l', c.local),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('-'),
          ),
          campo('v', c.visitante),
        ],
      ),
    );
  }
}
