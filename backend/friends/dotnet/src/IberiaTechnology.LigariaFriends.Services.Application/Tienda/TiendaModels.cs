namespace IberiaTechnology.LigariaFriends.Services.Application.Tienda;

public sealed record ComercioDto(Guid Id, string Nombre, string Tipo, string? Descripcion, string? Ciudad);
public sealed record ProductoDto(Guid Id, Guid ComercioId, string Nombre, decimal Precio, string? Categoria, string? Descripcion, string? ImagenUrl);
public sealed record PistaDto(Guid Id, Guid ComercioId, string Nombre, string Deporte, decimal PrecioHora, bool Cubierta);
public sealed record ReservaDto(Guid Id, string Pista, string Club, DateTimeOffset Inicio, decimal Precio);
public sealed record PedidoDto(Guid Id, string Comercio, string Producto, int Cantidad, decimal PrecioUnitario, string? Nota, string Estado,
    DateTimeOffset CreatedAt, string? Solicitante, string? Email);

public sealed record ActualizarComercioRequest(string? Nombre, string? Descripcion, string? Ciudad);
public sealed record GuardarProductoRequest(string? Nombre, decimal Precio, string? Categoria, string? Descripcion, string? ImagenUrl);
public sealed record GuardarPistaRequest(string? Nombre, string? Deporte, decimal PrecioHora, bool Cubierta);
public sealed record ReservarRequest(Guid PistaId, DateTimeOffset Inicio);
public sealed record SolicitarPedidoRequest(Guid ProductoId, int Cantidad, string? Nota);
public sealed record CambiarEstadoPedidoRequest(string? Estado);
