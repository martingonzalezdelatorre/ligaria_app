import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';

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

/// Implementación sobre la API .NET.
class ApiDerechosRepository implements DerechosRepository {
  ApiDerechosRepository(this._api);
  final ApiClient _api;

  @override
  Future<Map<String, ConsentimientoEstado>> consentimientos({
    String? orgId,
  }) async {
    final rows =
        (await _api.get('/api/consentimientos', query: {'organizacion': orgId})
                as List)
            .cast<Map<String, dynamic>>();
    return {
      for (final r in rows)
        r['jugadorId'] as String: ConsentimientoEstado(
          estado: r['estado'] as String,
          requerido: r['requerido'] as bool? ?? false,
          otorgadoEn: r['otorgadoEn'] == null
              ? null
              : DateTime.parse(r['otorgadoEn'] as String).toLocal(),
        ),
    };
  }

  @override
  Future<void> darConsentimiento(String jugadorId) =>
      _api.put('/api/jugadores/$jugadorId/consentimiento');

  @override
  Future<void> retirarConsentimiento(String jugadorId) =>
      _api.delete('/api/jugadores/$jugadorId/consentimiento');

  @override
  Future<String> exportar({String? jugadorId}) async =>
      const JsonEncoder.withIndent('  ').convert(
        await _api.get('/api/mis-datos', query: {'jugador': jugadorId}),
      );

  @override
  Future<void> eliminarMiCuenta() async {
    await _api.delete('/api/mi-cuenta');
    await _api.fijarToken(
      null,
    ); // la cuenta ya no existe: se cierra la sesión local
  }
}

final derechosRepositoryProvider = Provider<DerechosRepository>(
  (ref) => ApiDerechosRepository(ref.watch(apiProvider)),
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
