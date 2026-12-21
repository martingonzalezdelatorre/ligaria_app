import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';

/// Estado de la suscripción de una organización del usuario (`GET /api/suscripcion/mia`).
class SuscripcionOrg {
  const SuscripcionOrg({
    required this.organizacionId,
    required this.organizacion,
    required this.plan,
    required this.estado,
    this.hasta,
    this.diasRestantes,
    required this.gestiona,
  });
  final String organizacionId, organizacion;
  final String plan; // EXENTO | PRUEBA | MENSUAL | ANUAL | FUNDADOR
  final String estado; // EXENTA | PRUEBA | ACTIVA | CADUCADA
  final DateTime? hasta;
  final int? diasRestantes;

  /// Es responsable de la organización (administrador o organizador): puede renovar.
  final bool gestiona;

  bool get caducada => estado == 'CADUCADA';

  factory SuscripcionOrg.fromJson(Map<String, dynamic> j) => SuscripcionOrg(
    organizacionId: j['organizacionId'] as String,
    organizacion: j['organizacion'] as String,
    plan: j['plan'] as String,
    estado: j['estado'] as String,
    hasta: _fecha(j['hasta']),
    diasRestantes: (j['diasRestantes'] as num?)?.toInt(),
    gestiona: (j['gestiona'] as bool?) ?? false,
  );
}

/// Fila de la gestión de suscripciones del administrador de la plataforma (`GET /api/admin/suscripciones`).
class SuscripcionAdmin {
  const SuscripcionAdmin({
    required this.organizacionId,
    required this.nombre,
    required this.plan,
    required this.estado,
    this.pruebaHasta,
    this.suscripcionHasta,
    this.diasRestantes,
    this.nota,
    this.ultimoPago,
  });
  final String organizacionId, nombre, plan, estado;
  final DateTime? pruebaHasta, suscripcionHasta, ultimoPago;
  final int? diasRestantes;
  final String? nota;

  /// Fecha en que termina el periodo vigente (prueba o pagado).
  DateTime? get hasta => plan == 'PRUEBA' ? pruebaHasta : suscripcionHasta;

  factory SuscripcionAdmin.fromJson(Map<String, dynamic> j) => SuscripcionAdmin(
    organizacionId: j['organizacionId'] as String,
    nombre: j['nombre'] as String,
    plan: j['plan'] as String,
    estado: j['estado'] as String,
    pruebaHasta: _fecha(j['pruebaHasta']),
    suscripcionHasta: _fecha(j['suscripcionHasta']),
    diasRestantes: (j['diasRestantes'] as num?)?.toInt(),
    nota: j['nota'] as String?,
    ultimoPago: _fecha(j['ultimoPago']),
  );
}

class ResumenSuscripciones {
  const ResumenSuscripciones(
    this.organizaciones,
    this.fundadoresUsados,
    this.cupoFundador,
  );
  final List<SuscripcionAdmin> organizaciones;
  final int fundadoresUsados, cupoFundador;
}

class PagoSuscripcion {
  const PagoSuscripcion({
    required this.fecha,
    required this.plan,
    required this.importe,
    required this.desde,
    required this.hasta,
    this.referencia,
  });
  final DateTime fecha, desde, hasta;
  final String plan;
  final double importe;
  final String? referencia;
  factory PagoSuscripcion.fromJson(Map<String, dynamic> j) => PagoSuscripcion(
    fecha: DateTime.parse(j['fecha'] as String).toLocal(),
    plan: j['plan'] as String,
    importe: (j['importe'] as num).toDouble(),
    desde: DateTime.parse(j['periodoDesde'] as String).toLocal(),
    hasta: DateTime.parse(j['periodoHasta'] as String).toLocal(),
    referencia: j['referencia'] as String?,
  );
}

DateTime? _fecha(Object? v) =>
    v == null ? null : DateTime.parse(v as String).toLocal();

List<Map<String, dynamic>> _filas(Object? r) =>
    (r as List).cast<Map<String, dynamic>>();

class SuscripcionRepository {
  SuscripcionRepository(this._api);
  final ApiClient _api;

  Future<List<SuscripcionOrg>> mias() async =>
      _filas(await _api.get('/api/suscripcion/mia'))
          .map(SuscripcionOrg.fromJson)
          .toList();

  Future<ResumenSuscripciones> resumen() async {
    final j = await _api.get('/api/admin/suscripciones') as Map<String, dynamic>;
    return ResumenSuscripciones(
      _filas(j['organizaciones']).map(SuscripcionAdmin.fromJson).toList(),
      (j['fundadoresUsados'] as num).toInt(),
      (j['cupoFundador'] as num).toInt(),
    );
  }

  Future<List<PagoSuscripcion>> pagos(String orgId) async =>
      _filas(await _api.get('/api/admin/organizaciones/$orgId/pagos'))
          .map(PagoSuscripcion.fromJson)
          .toList();

  /// [plan]: EXENTO, PRUEBA, MENSUAL, ANUAL o FUNDADOR. Las fechas van en UTC.
  Future<void> cambiar(
    String orgId, {
    required String plan,
    DateTime? pruebaHasta,
    DateTime? suscripcionHasta,
    String? nota,
  }) => _api.put('/api/admin/organizaciones/$orgId/suscripcion', {
    'plan': plan,
    'pruebaHasta': pruebaHasta?.toUtc().toIso8601String(),
    'suscripcionHasta': suscripcionHasta?.toUtc().toIso8601String(),
    'nota': nota,
  });

  Future<void> registrarPago(
    String orgId, {
    required String plan,
    double? importe,
    String? referencia,
    int? meses,
  }) => _api.post('/api/admin/organizaciones/$orgId/pagos', {
    'plan': plan,
    'importe': importe,
    'referencia': referencia,
    'meses': meses,
  });
}

final suscripcionRepositoryProvider = Provider<SuscripcionRepository>(
  (ref) => SuscripcionRepository(ref.watch(apiProvider)),
);

/// Suscripción de las organizaciones del usuario. Si falla (sin red, demo…) no hay aviso: nunca debe estorbar.
final misSuscripcionesProvider =
    FutureProvider.autoDispose<List<SuscripcionOrg>>((ref) async {
      try {
        return await ref.watch(suscripcionRepositoryProvider).mias();
      } catch (_) {
        return const [];
      }
    });

final saSuscripcionesProvider =
    FutureProvider.autoDispose<ResumenSuscripciones>(
      (ref) => ref.watch(suscripcionRepositoryProvider).resumen(),
    );
