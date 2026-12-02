import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/idioma.dart';

/// Estado de confirmación del resultado de un partido: lo confirman todos sus jugadores o, si alguno
/// no lo hace, queda confirmado automáticamente a las 24 horas de registrarse (lo calcula el servidor).
class Confirmacion {
  const Confirmacion({
    required this.total,
    required this.confirmados,
    required this.yoJuego,
    required this.yoConfirmado,
    this.confirmadoServidor,
    this.confirmaHasta,
    this.borradoAutorizado = 0,
    this.yoAutoriceBorrado = false,
  });
  final int total, confirmados;

  /// Jugadores que ya han autorizado borrar el partido (hacen falta todos) y si yo soy uno.
  final int borradoAutorizado;
  final bool yoAutoriceBorrado;
  final bool yoJuego, yoConfirmado;

  /// Columna `confirmado` de la vista (incluye la confirmación automática); null en la demo.
  final bool? confirmadoServidor;

  /// Momento en que el resultado se confirma solo si nadie más lo confirma.
  final DateTime? confirmaHasta;
  bool get completa =>
      confirmadoServidor ?? (total > 0 && confirmados >= total);
  bool get puedoConfirmar => yoJuego && !yoConfirmado;
}

abstract class ConfirmacionRepositorio {
  /// Lo fija `main()`. Por defecto, en memoria (demo y tests).
  static ConfirmacionRepositorio instancia = ConfirmacionDemo();

  /// Confirmación de cada partido con resultado del grupo, por id de partido / amistoso.
  Future<Map<String, Confirmacion>> delGrupo(String? grupoId);

  Future<void> confirmar({String? amistosoId, String? partidoId});

  /// Autoriza borrar un partido con resultado. Devuelve true si ya lo autorizaron todos y se borró.
  Future<bool> autorizarBorrado({String? amistosoId, String? partidoId});

  /// Retira mi autorización de borrado mientras el partido no se haya borrado.
  Future<void> retirarAutorizacionBorrado({String? amistosoId, String? partidoId});
}

class ConfirmacionSupabase implements ConfirmacionRepositorio {
  SupabaseClient get _c => Supabase.instance.client;

  @override
  Future<Map<String, Confirmacion>> delGrupo(String? grupoId) async {
    final base = _c.from('v_confirmaciones').select();
    final filas = await (grupoId == null
        ? base.filter('grupo_id', 'is', null)
        : base.eq('grupo_id', grupoId));
    // Autorizaciones de borrado (si la migración aún no está aplicada, simplemente no hay).
    final autorizados = <String, int>{};
    final mias = <String>{};
    try {
      final yo = _c.auth.currentUser?.id;
      for (final f in await _c.from('borrado_autorizacion').select()) {
        final ref = (f['amistoso_id'] ?? f['partido_id']) as String;
        autorizados[ref] = (autorizados[ref] ?? 0) + 1;
        if (f['usuario_id'] == yo) mias.add(ref);
      }
    } catch (_) {}
    return {
      for (final f in filas)
        f['ref_id'] as String: Confirmacion(
          total: (f['total'] as num).toInt(),
          confirmados: (f['confirmados'] as num).toInt(),
          yoJuego: f['yo_juego'] as bool,
          yoConfirmado: f['yo_confirmado'] as bool,
          confirmadoServidor: f['confirmado'] as bool?,
          confirmaHasta: f['confirma_hasta'] == null
              ? null
              : DateTime.parse(f['confirma_hasta'] as String).toLocal(),
          borradoAutorizado: autorizados[f['ref_id']] ?? 0,
          yoAutoriceBorrado: mias.contains(f['ref_id']),
        ),
    };
  }

  @override
  Future<void> confirmar({String? amistosoId, String? partidoId}) async {
    await _c.rpc(
      'confirmar_resultado',
      params: {'p_amistoso': amistosoId, 'p_partido': partidoId},
    );
  }

  @override
  Future<bool> autorizarBorrado({String? amistosoId, String? partidoId}) async {
    final r = await _c.rpc(
      'autorizar_borrado',
      params: {'p_amistoso': amistosoId, 'p_partido': partidoId},
    );
    return r == true;
  }

  @override
  Future<void> retirarAutorizacionBorrado({
    String? amistosoId,
    String? partidoId,
  }) async {
    await _c.rpc(
      'retirar_autorizacion_borrado',
      params: {'p_amistoso': amistosoId, 'p_partido': partidoId},
    );
  }
}

/// En memoria: todo resultado nuevo es de un partido de 2 jugadores que ya confirmó el rival.
class ConfirmacionDemo implements ConfirmacionRepositorio {
  final _hechas = <String>{};

  /// Partidos cuyo borrado he autorizado (el rival demo nunca lo autoriza, así que no se borran).
  final _borrado = <String>{};

  @override
  Future<Map<String, Confirmacion>> delGrupo(String? grupoId) async => {};

  /// En la demo no hay filas que listar: se calcula por id.
  Confirmacion de(String id) {
    final confirmado = _hechas.contains(id);
    return Confirmacion(
      total: 2,
      confirmados: confirmado ? 2 : 1,
      yoJuego: true,
      yoConfirmado: confirmado,
      borradoAutorizado: _borrado.contains(id) ? 1 : 0,
      yoAutoriceBorrado: _borrado.contains(id),
    );
  }

  @override
  Future<void> confirmar({String? amistosoId, String? partidoId}) async {
    _hechas.add((amistosoId ?? partidoId)!);
  }

  @override
  Future<bool> autorizarBorrado({String? amistosoId, String? partidoId}) async {
    _borrado.add((amistosoId ?? partidoId)!);
    return false;
  }

  @override
  Future<void> retirarAutorizacionBorrado({
    String? amistosoId,
    String? partidoId,
  }) async {
    _borrado.remove((amistosoId ?? partidoId)!);
  }
}

/// Busca la confirmación de un partido; en demo la inventa a partir del id.
Confirmacion? confirmacionDe(Map<String, Confirmacion> m, String id) {
  final repo = ConfirmacionRepositorio.instancia;
  if (repo is ConfirmacionDemo) return repo.de(id);
  return m[id];
}

/// Etiqueta «Sin confirmar» / «Resultado confirmado» y, si te toca, el botón para confirmar.
class EstadoConfirmacion extends StatelessWidget {
  const EstadoConfirmacion({
    super.key,
    required this.c,
    this.onConfirmar,
    this.onBorrar,
  });
  final Confirmacion c;
  final VoidCallback? onConfirmar;

  /// Abre el diálogo para autorizar el borrado (solo lo ven los jugadores del partido).
  final VoidCallback? onBorrar;

  static String _fecha(DateTime d) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(d.day)}/${dos(d.month)} ${dos(d.hour)}:${dos(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final ok = c.completa;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ok
            ? Insignia(
                context.l10n.resultadoConfirmado,
                color: const Color(0xFF22C55E),
                icono: Icons.verified_rounded,
              )
            : Insignia(
                context.l10n.sinConfirmarN(c.confirmados, c.total),
                color: const Color(0xFFF59E0B),
                icono: Icons.hourglass_top_rounded,
              ),
        if (!ok && c.puedoConfirmar && onConfirmar != null)
          TextButton.icon(
            onPressed: onConfirmar,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(context.l10n.confirmar),
          ),
        if (!ok && c.confirmaHasta != null)
          Text(
            context.l10n.seConfirmaSolo(_fecha(c.confirmaHasta!)),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        if (c.borradoAutorizado > 0)
          Insignia(
            context.l10n.borradoAutorizadoN(c.borradoAutorizado, c.total),
            color: const Color(0xFFEF4444),
            icono: Icons.delete_outline_rounded,
          ),
        if (c.yoJuego && onBorrar != null)
          TextButton.icon(
            onPressed: onBorrar,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: Text(context.l10n.borrarPartido),
          ),
      ],
    );
  }
}
