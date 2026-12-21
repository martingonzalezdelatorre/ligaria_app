import '../../compartido/store_modelos.dart';
import '../../../core/idioma.dart';

export '../../compartido/store_modelos.dart';

/// Pista que un club alquila por turnos.
class Pista {
  const Pista({
    required this.id,
    required this.comercioId,
    required this.nombre,
    required this.deporte,
    required this.precioHora,
    this.cubierta = false,
    this.duracionMin = 60,
    this.ubicacion,
  });
  final String id, comercioId, nombre, deporte;
  final double precioHora;
  final bool cubierta;
  final int duracionMin;

  /// Solo si la pista está en un sitio distinto al club.
  final Ubicacion? ubicacion;

  factory Pista.desdeFila(Map<String, dynamic> f) => Pista(
    id: f['id'] as String,
    comercioId: f['comercio_id'] as String,
    nombre: f['nombre'] as String,
    deporte: f['deporte'] as String,
    precioHora: (f['precio_hora'] as num).toDouble(),
    cubierta: (f['cubierta'] as bool?) ?? false,
  );
}

/// Un turno de una pista, con su precio y si se puede reservar.
class Turno {
  const Turno({
    required this.inicio,
    required this.fin,
    required this.precio,
    this.libre = true,
  });
  final DateTime inicio, fin;
  final double precio;
  final bool libre;
}

/// Reserva de pista hecha por el usuario.
class Reserva {
  const Reserva({
    required this.id,
    required this.pista,
    required this.club,
    required this.inicio,
    required this.precio,
    this.fin,
    this.ubicacion,
    this.direccion,
  });
  final String id, pista, club;
  final DateTime inicio;
  final DateTime? fin;
  final Ubicacion? ubicacion;
  final String? direccion;
  final double precio;
  bool get futura => inicio.isAfter(DateTime.now());

  factory Reserva.desdeFila(Map<String, dynamic> f) {
    final p = f['pista'] as Map<String, dynamic>;
    final c = p['comercio'] as Map<String, dynamic>;
    return Reserva(
      id: f['id'] as String,
      pista: p['nombre'] as String,
      club: c['nombre'] as String,
      inicio: DateTime.parse(f['inicio'] as String).toLocal(),
      precio: (p['precio_hora'] as num).toDouble(),
    );
  }
}

/// Acceso a Store. [ApiStore] en producción, [StoreDemo] sin configuración.
abstract class StoreRepositorio {
  /// Lo fija `main()`; por defecto, datos de demostración.
  static StoreRepositorio instancia = StoreDemo();

  Future<List<Comercio>> comercios();
  Future<List<Producto>> productos(String comercioId);
  Future<List<Pista>> pistas(String comercioId);

  /// Turnos de la pista durante el día de [dia], libres y ocupados.
  Future<List<Turno>> turnos(String pistaId, DateTime dia);

  Future<void> reservar(String pistaId, DateTime inicio);
  Future<List<Reserva>> misReservas();
  Future<void> cancelar(String reservaId);

  Future<void> solicitar(String productoId, int cantidad, {String? nota});
  Future<List<Pedido>> misPedidos();

  /// El cliente cancela un pedido que sigue pendiente.
  Future<void> cancelarPedido(String pedidoId);
}

class StoreDemo implements StoreRepositorio {
  static const _comercios = [
    Comercio(
      id: 'c1',
      nombre: 'Pádel Pro Shop',
      tipo: TipoComercio.tienda,
      descripcion: 'Palas, ropa y accesorios de las mejores marcas.',
      ciudad: 'Madrid',
    ),
    Comercio(
      id: 'c2',
      nombre: 'Club Pádel Centro',
      tipo: TipoComercio.club,
      descripcion: 'Seis pistas de cristal, cuatro cubiertas.',
      ciudad: 'Madrid',
    ),
  ];
  static const _productos = [
    Producto(
      id: 'p1',
      comercioId: 'c1',
      nombre: 'Pala Carbono Control',
      precio: 129.9,
      categoria: 'Palas',
    ),
    Producto(
      id: 'p2',
      comercioId: 'c1',
      nombre: 'Pack 3 pelotas',
      precio: 6.5,
      categoria: 'Pelotas',
    ),
    Producto(
      id: 'p3',
      comercioId: 'c1',
      nombre: 'Zapatillas Court',
      precio: 74.9,
      categoria: 'Calzado',
    ),
  ];
  static const _pistas = [
    Pista(
      id: 'k1',
      comercioId: 'c2',
      nombre: 'Pista 1',
      deporte: 'Pádel',
      precioHora: 24,
      cubierta: true,
    ),
    Pista(
      id: 'k2',
      comercioId: 'c2',
      nombre: 'Pista 2',
      deporte: 'Pádel',
      precioHora: 20,
    ),
  ];

  @override
  Future<List<Comercio>> comercios() async => _comercios;

  @override
  Future<List<Producto>> productos(String comercioId) async => [
    for (final p in _productos)
      if (p.comercioId == comercioId) p,
  ];

  @override
  Future<List<Pista>> pistas(String comercioId) async => [
    for (final p in _pistas)
      if (p.comercioId == comercioId) p,
  ];

  // pistaId -> inicios reservados (por cualquiera); ids de las reservas propias.
  final _reservas = <({String id, String pistaId, DateTime inicio})>[];
  int _n = 0;

  @override
  Future<List<Turno>> turnos(String pistaId, DateTime dia) async {
    final precio = _pistas.firstWhere((p) => p.id == pistaId).precioHora;
    return [
      for (var h = 9; h < 23; h++)
        () {
          final inicio = DateTime(dia.year, dia.month, dia.day, h);
          return Turno(
            inicio: inicio,
            fin: inicio.add(const Duration(hours: 1)),
            precio: precio,
            libre:
                inicio.isAfter(DateTime.now()) &&
                !_reservas.any(
                  (r) => r.pistaId == pistaId && r.inicio == inicio,
                ),
          );
        }(),
    ];
  }

  @override
  Future<void> reservar(String pistaId, DateTime inicio) async {
    if (!inicio.isAfter(DateTime.now())) {
      throw StoreException(l10nActual.errReservaPasada);
    }
    if (_reservas.any((r) => r.pistaId == pistaId && r.inicio == inicio)) {
      throw StoreException(l10nActual.errHoraReservada);
    }
    _reservas.add((id: 'r${_n++}', pistaId: pistaId, inicio: inicio));
  }

  @override
  Future<List<Reserva>> misReservas() async {
    final ordenadas = [..._reservas]
      ..sort((a, b) => a.inicio.compareTo(b.inicio));
    return [
      for (final r in ordenadas)
        () {
          final p = _pistas.firstWhere((p) => p.id == r.pistaId);
          final c = _comercios.firstWhere((c) => c.id == p.comercioId);
          return Reserva(
            id: r.id,
            pista: p.nombre,
            club: c.nombre,
            inicio: r.inicio,
            fin: r.inicio.add(const Duration(hours: 1)),
            precio: p.precioHora,
          );
        }(),
    ];
  }

  @override
  Future<void> cancelar(String reservaId) async =>
      _reservas.removeWhere((r) => r.id == reservaId);

  final _pedidos = <Pedido>[];
  int _np = 0;

  @override
  Future<void> solicitar(
    String productoId,
    int cantidad, {
    String? nota,
  }) async {
    final p = _productos.firstWhere((p) => p.id == productoId);
    final c = _comercios.firstWhere((c) => c.id == p.comercioId);
    _pedidos.insert(
      0,
      Pedido(
        id: 'ped${_np++}',
        comercio: c.nombre,
        producto: p.nombre,
        cantidad: cantidad,
        precioUnitario: p.precio,
        estado: EstadoPedido.pendiente,
        creado: DateTime.now(),
        nota: (nota?.trim().isEmpty ?? true) ? null : nota!.trim(),
      ),
    );
  }

  @override
  Future<List<Pedido>> misPedidos() async => [..._pedidos];

  @override
  Future<void> cancelarPedido(String pedidoId) async {
    final i = _pedidos.indexWhere((p) => p.id == pedidoId);
    final p = _pedidos[i];
    if (p.estado != EstadoPedido.pendiente) {
      throw StoreException(l10nActual.errSoloPendientes);
    }
    _pedidos[i] = Pedido(
      id: p.id,
      comercio: p.comercio,
      producto: p.producto,
      cantidad: p.cantidad,
      precioUnitario: p.precioUnitario,
      estado: EstadoPedido.cancelado,
      creado: p.creado,
      nota: p.nota,
    );
  }
}
