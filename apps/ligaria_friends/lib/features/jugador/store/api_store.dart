import '../../../core/api.dart';
import '../../../core/idioma.dart';
import 'store_repositorio.dart';

/// Store del jugador contra la API .NET de Friends.
class ApiStore implements StoreRepositorio {
  ApiStore(this._api);
  final ApiClient _api;

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw StoreException(
        e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje,
      );
    }
  }

  Future<List<Map<String, dynamic>>> _lista(
    String ruta, {
    Map<String, String?>? query,
  }) async =>
      (await _api.get(ruta, query: query) as List).cast<Map<String, dynamic>>();

  @override
  Future<List<Comercio>> comercios() => _traducir(
    () async => [
      for (final f in await _lista('/api/store/comercios'))
        Comercio(
          id: f['id'] as String,
          nombre: f['nombre'] as String,
          tipo: TipoComercio.desde(f['tipo'] as String),
          descripcion: f['descripcion'] as String?,
          ciudad: f['ciudad'] as String?,
          direccion: f['direccion'] as String?,
          telefono: f['telefono'] as String?,
          ubicacion: ubicacionDe(f['latitud'], f['longitud']),
        ),
    ],
  );

  @override
  Future<List<Producto>> productos(String comercioId) => _traducir(
    () async => [
      for (final f in await _lista(
        '/api/store/comercios/$comercioId/productos',
      ))
        productoDesdeApi(f),
    ],
  );

  @override
  Future<List<Pista>> pistas(String comercioId) => _traducir(
    () async => [
      for (final f in await _lista('/api/store/comercios/$comercioId/pistas'))
        Pista(
          id: f['id'] as String,
          comercioId: f['comercioId'] as String,
          nombre: f['nombre'] as String,
          deporte: f['deporte'] as String,
          precioHora: (f['precioHora'] as num).toDouble(),
          cubierta: (f['cubierta'] as bool?) ?? false,
          duracionMin: (f['duracionMin'] as num?)?.toInt() ?? 60,
          ubicacion: ubicacionDe(f['latitud'], f['longitud']),
        ),
    ],
  );

  @override
  Future<List<Turno>> turnos(
    String pistaId,
    DateTime dia,
  ) => _traducir(() async {
    final fecha =
        '${dia.year}-${'${dia.month}'.padLeft(2, '0')}-${'${dia.day}'.padLeft(2, '0')}';
    return [
      for (final f in await _lista(
        '/api/store/pistas/$pistaId/disponibilidad',
        query: {'fecha': fecha},
      ))
        Turno(
          inicio: DateTime.parse(f['inicio'] as String).toLocal(),
          fin: DateTime.parse(f['fin'] as String).toLocal(),
          precio: (f['precio'] as num).toDouble(),
          libre: f['estado'] == 'LIBRE',
        ),
    ];
  });

  @override
  Future<void> reservar(String pistaId, DateTime inicio) => _traducir(
    () => _api.post('/api/store/reservas', {
      'pistaId': pistaId,
      'inicio': inicio.toUtc().toIso8601String(),
    }),
  );

  @override
  Future<List<Reserva>> misReservas() => _traducir(
    () async => [
      for (final f in await _lista('/api/store/reservas'))
        Reserva(
          id: f['id'] as String,
          pista: f['pista'] as String,
          club: f['club'] as String,
          inicio: DateTime.parse(f['inicio'] as String).toLocal(),
          precio: (f['precio'] as num).toDouble(),
          fin: f['fin'] == null
              ? null
              : DateTime.parse(f['fin'] as String).toLocal(),
          ubicacion: ubicacionDe(f['latitud'], f['longitud']),
          direccion: f['direccion'] as String?,
        ),
    ],
  );

  @override
  Future<void> cancelar(String reservaId) =>
      _traducir(() => _api.delete('/api/store/reservas/$reservaId'));

  @override
  Future<void> solicitar(String productoId, int cantidad, {String? nota}) =>
      _traducir(
        () => _api.post('/api/store/pedidos', {
          'productoId': productoId,
          'cantidad': cantidad,
          'nota': nota,
        }),
      );

  @override
  Future<List<Pedido>> misPedidos() => _traducir(
    () async => [
      for (final f in await _lista('/api/store/pedidos')) pedidoDesdeApi(f),
    ],
  );

  @override
  Future<void> cancelarPedido(String pedidoId) => _traducir(
    () => _api.put('/api/store/pedidos/$pedidoId/estado', {
      'estado': EstadoPedido.cancelado.codigo,
    }),
  );
}

/// Producto en el formato de la API (camelCase).
Producto productoDesdeApi(Map<String, dynamic> f) => Producto(
  id: f['id'] as String,
  comercioId: f['comercioId'] as String,
  nombre: f['nombre'] as String,
  precio: (f['precio'] as num).toDouble(),
  categoria: f['categoria'] as String?,
  descripcion: f['descripcion'] as String?,
  imagenUrl: f['imagenUrl'] as String?,
);

/// Pedido en el formato de la API (camelCase).
Pedido pedidoDesdeApi(Map<String, dynamic> f) => Pedido(
  id: f['id'] as String,
  comercio: f['comercio'] as String,
  producto: f['producto'] as String,
  cantidad: (f['cantidad'] as num).toInt(),
  precioUnitario: (f['precioUnitario'] as num).toDouble(),
  estado: EstadoPedido.desde(f['estado'] as String),
  creado: DateTime.parse(f['createdAt'] as String).toLocal(),
  nota: f['nota'] as String?,
  solicitante: f['solicitante'] as String?,
  email: f['email'] as String?,
);
