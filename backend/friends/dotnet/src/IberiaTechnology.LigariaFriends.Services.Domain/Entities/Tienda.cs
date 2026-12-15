namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

using IberiaTechnology.LigariaFriends.Services.Domain.Enums;

/// <summary>Producto en venta de una tienda.</summary>
public class Producto
{
    public Guid Id { get; set; }
    public Guid ComercioId { get; set; }
    public string Nombre { get; set; } = null!;
    public string? Categoria { get; set; }
    public string? Descripcion { get; set; }
    public decimal Precio { get; set; }
    public string? ImagenUrl { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Comercio Comercio { get; set; } = null!;
}

/// <summary>Pista que un club alquila por horas.</summary>
public class Pista
{
    public Guid Id { get; set; }
    public Guid ComercioId { get; set; }
    public string Nombre { get; set; } = null!;
    public string Deporte { get; set; } = "Pádel";
    public bool Cubierta { get; set; }
    public decimal PrecioHora { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Comercio Comercio { get; set; } = null!;
}

/// <summary>Una hora de pista reservada por un usuario (una sola reserva por pista y hora).</summary>
public class Reserva
{
    public Guid Id { get; set; }
    public Guid PistaId { get; set; }
    public Guid UsuarioId { get; set; }
    public DateTimeOffset Inicio { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Pista Pista { get; set; } = null!;
}

/// <summary>Solicitud de un producto a una tienda. Guarda nombre y precio del momento, aunque el producto cambie o se borre.</summary>
public class Pedido
{
    public Guid Id { get; set; }
    public Guid ComercioId { get; set; }
    public Guid? ProductoId { get; set; }
    public Guid UsuarioId { get; set; }
    public string ProductoNombre { get; set; } = null!;
    public int Cantidad { get; set; }
    public decimal PrecioUnitario { get; set; }
    public string? Nota { get; set; }
    public PedidoEstado Estado { get; set; } = PedidoEstado.Pendiente;
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Comercio Comercio { get; set; } = null!;
    public Usuario Usuario { get; set; } = null!;
}
