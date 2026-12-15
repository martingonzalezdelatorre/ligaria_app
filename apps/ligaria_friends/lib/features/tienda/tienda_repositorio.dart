import '../compartido/store_modelos.dart';
import '../../core/idioma.dart';

export '../compartido/store_modelos.dart';

/// Acceso del perfil Tienda: su comercio, su catálogo y los pedidos que recibe.
/// [ApiTienda] en producción, [TiendaDemo] sin configuración.
abstract class TiendaRepositorio {
  /// Lo fija `main()`; por defecto, datos de demostración.
  static TiendaRepositorio instancia = TiendaDemo();

  Future<Comercio> miTienda();
  Future<List<Producto>> productos();

  /// Crea el producto, o lo actualiza si [id] no es null.
  Future<void> guardarProducto({
    String? id,
    required String nombre,
    required double precio,
    String? categoria,
    String? descripcion,
    String? imagenUrl,
  });
  Future<void> eliminarProducto(String id);

  Future<List<Pedido>> pedidosRecibidos();
  Future<void> cambiarEstado(String pedidoId, EstadoPedido estado);
}

class TiendaDemo implements TiendaRepositorio {
  static const _tienda = Comercio(
    id: 'demo-tienda',
    nombre: 'Tienda Demo',
    tipo: TipoComercio.tienda,
    ciudad: 'Madrid',
  );
  final _productos = <Producto>[
    const Producto(
      id: 't1',
      comercioId: 'demo-tienda',
      nombre: 'Pala Carbono Control',
      precio: 129.9,
      categoria: 'Palas',
    ),
    const Producto(
      id: 't2',
      comercioId: 'demo-tienda',
      nombre: 'Pack 3 pelotas',
      precio: 6.5,
      categoria: 'Pelotas',
    ),
  ];
  late final _pedidos = <Pedido>[
    Pedido(
      id: 'dp1',
      comercio: 'Tienda Demo',
      producto: 'Pack 3 pelotas',
      cantidad: 4,
      precioUnitario: 6.5,
      estado: EstadoPedido.pendiente,
      creado: DateTime.now().subtract(const Duration(hours: 3)),
      nota: 'Las recojo el sábado',
      solicitante: 'Lucía',
      email: 'lucia@ejemplo.es',
    ),
  ];
  int _n = 0;

  @override
  Future<Comercio> miTienda() async => _tienda;

  @override
  Future<List<Producto>> productos() async => [..._productos];

  @override
  Future<void> guardarProducto({
    String? id,
    required String nombre,
    required double precio,
    String? categoria,
    String? descripcion,
    String? imagenUrl,
  }) async {
    String? vacio(String? v) => (v?.trim().isEmpty ?? true) ? null : v!.trim();
    final p = Producto(
      id: id ?? 'nuevo${_n++}',
      comercioId: _tienda.id,
      nombre: nombre.trim(),
      precio: precio,
      categoria: vacio(categoria),
      descripcion: vacio(descripcion),
      imagenUrl: vacio(imagenUrl),
    );
    final i = _productos.indexWhere((x) => x.id == id);
    i == -1 ? _productos.add(p) : _productos[i] = p;
  }

  @override
  Future<void> eliminarProducto(String id) async =>
      _productos.removeWhere((p) => p.id == id);

  @override
  Future<List<Pedido>> pedidosRecibidos() async => [..._pedidos];

  @override
  Future<void> cambiarEstado(String pedidoId, EstadoPedido estado) async {
    final i = _pedidos.indexWhere((p) => p.id == pedidoId);
    final p = _pedidos[i];
    if (p.estado.cerrado) {
      throw StoreException(l10nActual.errPedidoCerrado);
    }
    _pedidos[i] = Pedido(
      id: p.id,
      comercio: p.comercio,
      producto: p.producto,
      cantidad: p.cantidad,
      precioUnitario: p.precioUnitario,
      estado: estado,
      creado: p.creado,
      nota: p.nota,
      solicitante: p.solicitante,
      email: p.email,
    );
  }
}
