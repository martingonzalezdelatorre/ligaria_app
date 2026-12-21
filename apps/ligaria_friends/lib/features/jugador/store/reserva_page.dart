import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'como_llegar.dart';
import 'store_repositorio.dart';
import '../../../core/idioma.dart';

const _diasVisibles = 14;

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _dia(DateTime d) {
  final n = l10nActual.diasCortos.split(',')[d.weekday - 1];
  return '${n[0].toUpperCase()}${n.substring(1)} ${d.day}/${d.month.toString().padLeft(2, '0')}';
}

/// Elegir día y turno para reservar una pista.
class ReservaPage extends StatefulWidget {
  const ReservaPage({
    super.key,
    required this.pista,
    required this.repo,
    this.club,
  });
  final Pista pista;
  final Comercio? club;
  final StoreRepositorio repo;
  @override
  State<ReservaPage> createState() => _ReservaPageState();
}

class _ReservaPageState extends State<ReservaPage> {
  final _hoy = DateTime.now();
  late DateTime _dia0 = DateTime(_hoy.year, _hoy.month, _hoy.day);
  late Future<List<Turno>> _turnos = widget.repo.turnos(widget.pista.id, _dia0);

  void _cargar() {
    _turnos = widget.repo.turnos(widget.pista.id, _dia0);
  }

  Future<void> _reservar(Turno turno) async {
    final inicio = turno.inicio;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.l10n.confirmarReserva),
        content: Text(
          c.l10n.reservaDeA(
            widget.pista.nombre,
            _dia(inicio),
            _hora(inicio),
            _hora(turno.fin),
            euros(turno.precio),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.l10n.cancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.l10n.reservar),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repo.reservar(widget.pista.id, inicio);
      if (!mounted) return;
      avisar(context, context.l10n.reservaConfirmada);
    } on StoreException catch (e) {
      if (!mounted) return;
      avisar(context, e.mensaje);
    }
    if (mounted) setState(_cargar);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final dias = [
      for (var i = 0; i < _diasVisibles; i++)
        DateTime(_hoy.year, _hoy.month, _hoy.day + i),
    ];
    final ruta = enlaceComoLlegar(
      widget.pista.ubicacion ?? widget.club?.ubicacion,
      widget.club?.direccion,
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.pista.nombre)),
      body: FondoBlobs(
        child: SafeArea(
          child: ContenidoCentrado(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
              children: [
                Text(
                  context.l10n.turnosDe(widget.pista.duracionMin),
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (ruta != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: () => abrirComoLlegar(context, ruta),
                      icon: const Icon(Icons.directions_outlined),
                      label: Text(context.l10n.comoLlegar),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final d in dias)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(_dia(d)),
                            selected: d == _dia0,
                            onSelected: (_) => setState(() {
                              _dia0 = d;
                              _cargar();
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                FutureBuilder<List<Turno>>(
                  future: _turnos,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: Cargando()),
                      );
                    }
                    if (snap.hasError) {
                      return EstadoVacio(
                        icono: Icons.error_outline,
                        texto: '${snap.error}',
                      );
                    }
                    final turnos = snap.data!;
                    if (turnos.isEmpty) {
                      return EstadoVacio(
                        icono: Icons.event_busy_outlined,
                        texto: context.l10n.sinTurnos,
                      );
                    }
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final turno in turnos)
                          _BotonTurno(turno: turno, onTap: _reservar),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  context.l10n.horasGris,
                  style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BotonTurno extends StatelessWidget {
  const _BotonTurno({required this.turno, required this.onTap});
  final Turno turno;
  final void Function(Turno) onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: turno.libre ? () => onTap(turno) : null,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_hora(turno.inicio)),
          Text(
            euros(turno.precio),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

/// Reservas del usuario, con opción de cancelar las futuras.
class MisReservasPage extends StatefulWidget {
  const MisReservasPage({super.key, required this.repo});
  final StoreRepositorio repo;
  @override
  State<MisReservasPage> createState() => _MisReservasPageState();
}

class _MisReservasPageState extends State<MisReservasPage> {
  late Future<List<Reserva>> _reservas = widget.repo.misReservas();

  Future<void> _cancelar(Reserva r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.l10n.cancelarReserva),
        content: Text(
          '${r.club} · ${r.pista} · ${_dia(r.inicio)} ${_hora(r.inicio)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.l10n.mantener),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.l10n.cancelarReserva),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repo.cancelar(r.id);
    } on StoreException catch (e) {
      if (mounted) avisar(context, e.mensaje);
    }
    if (mounted) {
      setState(() {
        _reservas = widget.repo.misReservas();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final marca = Marca.de(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.misReservas)),
      body: FondoBlobs(
        child: SafeArea(
          child: ContenidoCentrado(
            child: FutureBuilder<List<Reserva>>(
              future: _reservas,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: Cargando());
                }
                if (snap.hasError) {
                  return EstadoVacio(
                    icono: Icons.error_outline,
                    texto: '${snap.error}',
                  );
                }
                final lista = snap.data!;
                if (lista.isEmpty) {
                  return EstadoVacio(
                    icono: Icons.event_busy_outlined,
                    texto: context.l10n.aunNoReservas,
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
                  itemCount: lista.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final r = lista[i];
                    final ruta = enlaceComoLlegar(r.ubicacion, r.direccion);
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: marca.superficie,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: marca.borde),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_available_outlined,
                            color: r.futura ? cs.primary : cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r.club} · ${r.pista}',
                                  style: t.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${_dia(r.inicio)} · ${_hora(r.inicio)}${r.fin == null ? '' : '–${_hora(r.fin!)}'} · ${euros(r.precio)}',
                                  style: t.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (r.futura && ruta != null)
                            IconButton(
                              tooltip: context.l10n.comoLlegar,
                              onPressed: () => abrirComoLlegar(context, ruta),
                              icon: const Icon(Icons.directions_outlined),
                            ),
                          if (r.futura)
                            IconButton(
                              tooltip: context.l10n.cancelar,
                              onPressed: () => _cancelar(r),
                              icon: const Icon(Icons.close_rounded),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
