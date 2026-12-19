import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';

/// Estado del consentimiento del tutor de un menor.
class ConsentimientoEstado {
  const ConsentimientoEstado({
    required this.estado,
    required this.requerido,
    this.otorgadoEn,
    this.jugadorId = '',
    this.nombre = '',
    this.apellidos,
    this.soyTutor = false,
    this.versionTexto,
    this.escuela,
    this.escuelaCif,
    this.escuelaDireccion,
    this.escuelaEmail,
  });
  final String estado; // pendiente | otorgado | retirado
  final bool requerido; // menor de 14 años
  final DateTime? otorgadoEn;
  final String jugadorId, nombre;
  final String? apellidos;

  /// Soy madre, padre o tutor de este menor (y no solo administrador de su escuela).
  final bool soyTutor;
  final String? versionTexto,
      escuela,
      escuelaCif,
      escuelaDireccion,
      escuelaEmail;
  bool get otorgado => estado == 'otorgado';
  bool get pendiente => estado == 'pendiente';
  String get nombreCompleto => [
    nombre,
    apellidos,
  ].whereType<String>().where((t) => t.isNotEmpty).join(' ');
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
          jugadorId: r['jugadorId'] as String,
          nombre: r['nombre'] as String? ?? '',
          apellidos: r['apellidos'] as String?,
          soyTutor: r['soyTutor'] as bool? ?? false,
          versionTexto: r['versionTexto'] as String?,
          escuela: r['escuelaNombre'] as String?,
          escuelaCif: r['escuelaCif'] as String?,
          escuelaDireccion: r['escuelaDireccion'] as String?,
          escuelaEmail: r['escuelaEmail'] as String?,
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

/// Menores de 14 años de los que soy tutor y aún no tienen el consentimiento dado (ni retirado a propósito).
final consentimientosPendientesProvider =
    Provider.autoDispose<List<ConsentimientoEstado>>((ref) {
      final todos = ref.watch(misConsentimientosProvider).value ?? const {};
      return [
        for (final c in todos.values)
          if (c.soyTutor && c.requerido && c.pendiente) c,
      ];
    });
