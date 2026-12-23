import 'package:flutter/material.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/estados.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import 'detalle_ancho.dart';

/// Detalle de partido, con los estados abierto, confirmado, completo y cancelado.
class MatchDetailPage extends StatefulWidget {
  const MatchDetailPage({super.key, required this.partidoId});
  final String partidoId;
  @override
  State<MatchDetailPage> createState() => _MatchDetailPageState();
}

class _MatchDetailPageState extends State<MatchDetailPage> {
  bool _trabajando = false;

  Future<void> _unirse(Partido p) async {
    setState(() => _trabajando = true);
    final store = context.comunidadAccion;
    await store.unirse(p.id);
    if (!mounted) return;
    setState(() => _trabajando = false);
    mostrarAviso(context, 'Te has apuntado a «${p.titulo}». ¡Nos vemos en pista!');
  }

  Future<void> _salir(Partido p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Salir del partido?', style: Tipo.titulo(24)),
        content: Text('Dejarás tu plaza libre para otros jugadores.', style: Tipo.cuerpo),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Quedarme')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Salir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _trabajando = true);
    await context.comunidadAccion.salir(p.id);
    if (!mounted) return;
    setState(() => _trabajando = false);
    mostrarAviso(context, 'Has salido del partido.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final p = s.partido(widget.partidoId);
    if (p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const MarcoPagina(child: EmptyState(titulo: 'Este partido ya no existe.', texto: 'Puede que lo hayan retirado.', icono: Icons.event_busy_outlined)),
      );
    }
    final dentro = s.inscrito(p);
    void avisarme() {
      s.alternarAvisarme(p.id);
      mostrarAviso(context, s.avisarme(p.id) ? 'Te avisaremos si se libera una plaza.' : 'Aviso desactivado.');
    }

    return DetalleAncho(
      partido: p,
      dentro: dentro,
      trabajando: _trabajando,
      bloqueo: dentro ? null : s.motivoNoPuedeUnirse(p),
      onUnirse: () => _unirse(p),
      onSalir: () => _salir(p),
      onAvisarme: avisarme,
    );
  }
}
