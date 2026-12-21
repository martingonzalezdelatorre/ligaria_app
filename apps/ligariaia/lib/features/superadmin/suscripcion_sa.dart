import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/api.dart';
import '../../data/suscripcion_repository.dart';

// Pantalla del administrador de la plataforma: el texto va en español (no se traduce).

String etiquetaPlan(String plan) => switch (plan) {
  'PRUEBA' => 'Prueba',
  'MENSUAL' => 'Mensual',
  'ANUAL' => 'Anual',
  'FUNDADOR' => 'Club fundador',
  _ => 'Exento',
};

String etiquetaEstado(String estado) => switch (estado) {
  'PRUEBA' => 'En prueba',
  'ACTIVA' => 'Activa',
  'CADUCADA' => 'Caducada',
  _ => 'Sin límite',
};

String _dia(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Texto corto para la lista de organizaciones: «Prueba · quedan 12 días».
String resumenSuscripcion(SuscripcionAdmin s) {
  final dias = s.diasRestantes;
  final resto = s.estado == 'CADUCADA'
      ? 'caducada'
      : dias == null
      ? 'sin límite'
      : s.hasta == null
      ? ''
      : 'hasta ${_dia(s.hasta!)}';
  return '${etiquetaPlan(s.plan)} · $resto'.trim();
}

Future<void> mostrarSuscripcion(
  BuildContext context,
  SuscripcionAdmin s,
  VoidCallback alCambiar,
) async {
  final cambiado = await mostrarFormulario<bool>(
    context,
    (_) => _GestionSuscripcion(s),
  );
  if (cambiado == true) alCambiar();
}

class _GestionSuscripcion extends ConsumerStatefulWidget {
  const _GestionSuscripcion(this.s);
  final SuscripcionAdmin s;
  @override
  ConsumerState<_GestionSuscripcion> createState() =>
      _GestionSuscripcionState();
}

class _GestionSuscripcionState extends ConsumerState<_GestionSuscripcion> {
  bool _pago = true;
  String _plan = 'MENSUAL';
  final _importe = TextEditingController();
  final _meses = TextEditingController();
  final _referencia = TextEditingController();
  final _nota = TextEditingController();
  DateTime? _hasta;
  bool _enviando = false;
  late Future<List<PagoSuscripcion>> _pagos;

  @override
  void initState() {
    super.initState();
    _nota.text = widget.s.nota ?? '';
    _plan = widget.s.plan == 'PRUEBA' || widget.s.plan == 'EXENTO'
        ? 'MENSUAL'
        : widget.s.plan;
    _pagos = ref
        .read(suscripcionRepositoryProvider)
        .pagos(widget.s.organizacionId);
  }

  @override
  void dispose() {
    _importe.dispose();
    _meses.dispose();
    _referencia.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: _hasta ?? hoy.add(const Duration(days: 30)),
      firstDate: hoy.subtract(const Duration(days: 365)),
      lastDate: hoy.add(const Duration(days: 365 * 5)),
    );
    if (f != null) setState(() => _hasta = f);
  }

  Future<void> _guardar() async {
    final repo = ref.read(suscripcionRepositoryProvider);
    final id = widget.s.organizacionId;
    setState(() => _enviando = true);
    try {
      if (_pago) {
        final importe = _importe.text.trim().isEmpty
            ? null
            : double.tryParse(_importe.text.trim().replaceAll(',', '.'));
        final meses = _meses.text.trim().isEmpty
            ? null
            : int.tryParse(_meses.text.trim());
        if ((_importe.text.trim().isNotEmpty && importe == null) ||
            (_meses.text.trim().isNotEmpty && meses == null)) {
          throw ApiException(400, 'Importe o meses no válidos.');
        }
        await repo.registrarPago(
          id,
          plan: _plan,
          importe: importe,
          referencia: _referencia.text.trim().isEmpty
              ? null
              : _referencia.text.trim(),
          meses: meses,
        );
      } else {
        final prueba = _plan == 'PRUEBA';
        await repo.cambiar(
          id,
          plan: _plan,
          pruebaHasta: prueba ? _hasta : null,
          suscripcionHasta: (!prueba && _plan != 'EXENTO') ? _hasta : null,
          nota: _nota.text.trim().isEmpty ? null : _nota.text.trim(),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, e.mensaje);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, 'No se pudo guardar.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final planes = _pago
        ? const ['MENSUAL', 'ANUAL', 'FUNDADOR']
        : const ['EXENTO', 'PRUEBA', 'MENSUAL', 'ANUAL', 'FUNDADOR'];
    if (!planes.contains(_plan)) _plan = planes.first;
    return HojaFormulario(
      icono: Icons.workspace_premium_outlined,
      titulo: s.nombre,
      subtitulo:
          '${etiquetaPlan(s.plan)} · ${etiquetaEstado(s.estado)}'
          '${s.hasta == null ? '' : ' · hasta ${_dia(s.hasta!)}'}',
      etiquetaAccion: _pago ? 'Registrar pago' : 'Guardar plan',
      iconoAccion: Icons.check_rounded,
      onAccion: _enviando ? null : _guardar,
      enviando: _enviando,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Registrar pago')),
            ButtonSegment(value: false, label: Text('Cambiar plan')),
          ],
          selected: {_pago},
          onSelectionChanged: (v) => setState(() => _pago = v.first),
        ),
        espacioCampo,
        DropdownButtonFormField<String>(
          key: Key('susc-plan-$_pago'),
          initialValue: _plan,
          decoration: decoracionCampo('Plan', Icons.workspace_premium_outlined),
          items: [
            for (final p in planes)
              DropdownMenuItem(value: p, child: Text(etiquetaPlan(p))),
          ],
          onChanged: (v) => setState(() => _plan = v ?? _plan),
        ),
        espacioCampo,
        if (_pago) ...[
          TextField(
            controller: _importe,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: decoracionCampo(
              'Importe en € (vacío = tarifa)',
              Icons.euro,
            ),
          ),
          espacioCampo,
          TextField(
            controller: _meses,
            keyboardType: TextInputType.number,
            decoration: decoracionCampo(
              'Meses (vacío = 12 en anual, 1 en el resto)',
              Icons.date_range_outlined,
            ),
          ),
          espacioCampo,
          TextField(
            controller: _referencia,
            decoration: decoracionCampo(
              'Referencia (factura, transferencia…)',
              Icons.receipt_long_outlined,
            ),
          ),
        ] else ...[
          if (_plan != 'EXENTO')
            OutlinedButton.icon(
              onPressed: _elegirFecha,
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _hasta == null
                    ? (_plan == 'PRUEBA'
                          ? 'Prueba hasta: 30 días desde hoy'
                          : 'Pagado hasta: elegir fecha')
                    : '${_plan == 'PRUEBA' ? 'Prueba' : 'Pagado'} hasta ${_dia(_hasta!)}',
              ),
            ),
          espacioCampo,
          TextField(
            controller: _nota,
            maxLength: 500,
            decoration: decoracionCampo(
              'Nota interna de facturación',
              Icons.notes_outlined,
            ),
          ),
        ],
        espacioCampo,
        Text('Pagos registrados', style: Theme.of(context).textTheme.titleSmall),
        FutureBuilder<List<PagoSuscripcion>>(
          future: _pagos,
          builder: (context, snap) {
            if (snap.hasError) return const Text('No se pudieron cargar los pagos.');
            if (!snap.hasData) return const LinearProgressIndicator();
            final l = snap.data!;
            if (l.isEmpty) return const Text('Todavía no hay pagos.');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final p in l.take(8))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${_dia(p.fecha)} · ${etiquetaPlan(p.plan)} · '
                      '${p.importe.toStringAsFixed(2)} € · hasta ${_dia(p.hasta)}'
                      '${p.referencia == null ? '' : ' · ${p.referencia}'}',
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
