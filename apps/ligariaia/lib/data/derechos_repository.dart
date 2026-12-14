import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Estado del consentimiento del tutor de un menor.
class ConsentimientoEstado {
  const ConsentimientoEstado({
    required this.estado,
    required this.requerido,
    this.otorgadoEn,
  });
  final String estado; // pendiente | otorgado | retirado
  final bool requerido; // menor de 14 años
  final DateTime? otorgadoEn;
  bool get otorgado => estado == 'otorgado';
}

/// Derechos sobre los datos personales: consentimiento del tutor, acceso/portabilidad y supresión.
abstract class DerechosRepository {
  /// jugador_id → estado, de los menores que veo (mis hijos, o los de mi escuela si la administro).
  Future<Map<String, ConsentimientoEstado>> consentimientos({String? orgId});
  Future<void> darConsentimiento(String jugadorId);
  Future<void> retirarConsentimiento(String jugadorId);

  /// Copia de mis datos (o de un jugador) en JSON legible.
  Future<String> exportar({String? jugadorId});
  Future<void> eliminarMiCuenta();
}

class SupabaseDerechosRepository implements DerechosRepository {
  SupabaseClient get _c => Supabase.instance.client;

  @override
  Future<Map<String, ConsentimientoEstado>> consentimientos({
    String? orgId,
  }) async {
    var q = _c
        .from('v_consentimientos')
        .select('jugador_id, estado, requerido, otorgado_en');
    if (orgId != null) q = q.eq('organizacion_id', orgId);
    final rows = await q;
    return {
      for (final r in rows)
        r['jugador_id'] as String: ConsentimientoEstado(
          estado: r['estado'] as String,
          requerido: r['requerido'] as bool? ?? false,
          otorgadoEn: r['otorgado_en'] == null
              ? null
              : DateTime.parse(r['otorgado_en'] as String).toLocal(),
        ),
    };
  }

  @override
  Future<void> darConsentimiento(String jugadorId) =>
      _c.rpc('dar_consentimiento', params: {'p_jugador': jugadorId});

  @override
  Future<void> retirarConsentimiento(String jugadorId) =>
      _c.rpc('retirar_consentimiento', params: {'p_jugador': jugadorId});

  @override
  Future<String> exportar({String? jugadorId}) async {
    final r = await _c.rpc(
      'exportar_datos',
      params: jugadorId == null ? null : {'p_jugador': jugadorId},
    );
    return const JsonEncoder.withIndent('  ').convert(r);
  }

  @override
  Future<void> eliminarMiCuenta() => _c.rpc('eliminar_mi_cuenta');
}

final derechosRepositoryProvider = Provider<DerechosRepository>(
  (ref) => SupabaseDerechosRepository(),
);

/// Consentimientos de mis hijos. Si el servidor aún no tiene la migración 0028 devuelve vacío.
final misConsentimientosProvider =
    FutureProvider.autoDispose<Map<String, ConsentimientoEstado>>((ref) async {
      try {
        return await ref.watch(derechosRepositoryProvider).consentimientos();
      } catch (_) {
        return const {};
      }
    });

/// Consentimientos de los menores de una escuela (para su administrador).
final consentimientosOrgProvider = FutureProvider.autoDispose
    .family<Map<String, ConsentimientoEstado>, String>((ref, orgId) async {
      try {
        return await ref
            .watch(derechosRepositoryProvider)
            .consentimientos(orgId: orgId);
      } catch (_) {
        return const {};
      }
    });
