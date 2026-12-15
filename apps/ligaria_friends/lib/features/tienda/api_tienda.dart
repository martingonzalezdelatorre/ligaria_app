import '../../core/api.dart';
import '../../core/idioma.dart';
import '../jugador/store/api_store.dart';
import 'tienda_repositorio.dart';

/// Perfil Tienda contra la API .NET de Friends: su comercio, su catálogo y los pedidos que recibe.
class ApiTienda implements TiendaRepositorio {
  ApiTienda(this._api);
  final ApiClient _api;

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw StoreException(e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje);
    }
  }

  @override
  Future<Comercio> miTienda() => _traducir(() async {
    final f = await _api.get('/api/mi-tienda') as Map<String, dynamic>;
    return Comercio(
      id: f['id'] as String,
      nombre: f['nombre'] as String,
      tipo: TipoComercio.desde(f['tipo'] as String),
      descripcion: f['descripcion'] as String?,
      ciudad: f['ciudad'] as String?,
    );
  });

  @override
  Future<List<Producto>> productos() => _traducir(
    () async => [for (final f in (await _api.get('/api/mi-tienda/productos') as List).cast<Map<String, dynamic>>()) productoDesdeApi(f)],
  );

  @override
  Future<void> guardarProducto({
    String? id,
    required String nombre,
    required double precio,
    String? categoria,
    String? descripcion,
    String? imagenUrl,
  }) => _traducir(() async {
    String? vacio(String? v) => (v?.trim().isEmpty ?? true) ? null : v!.trim();
    final cuerpo = {
      'nombre': nombre.trim(),
      'precio': precio,
      'categoria': vacio(categoria),
      'descripcion': vacio(descripcion),
      'imagenUrl': vacio(imagenUrl),
    };
    if (id == null) {
      await _api.post('/api/mi-tienda/productos', cuerpo);
    } else {
      await _api.put('/api/mi-tienda/productos/$id', cuerpo);
    }
  });

  @override
  Future<void> eliminarProducto(String id) => _traducir(() => _api.delete('/api/mi-tienda/productos/$id'));

  @override
  Future<List<Pedido>> pedidosRecibidos() => _traducir(
    () async => [for (final f in (await _api.get('/api/mi-tienda/pedidos') as List).cast<Map<String, dynamic>>()) pedidoDesdeApi(f)],
  );

  @override
  Future<void> cambiarEstado(String pedidoId, EstadoPedido estado) =>
      _traducir(() => _api.put('/api/store/pedidos/$pedidoId/estado', {'estado': estado.codigo}));
}
