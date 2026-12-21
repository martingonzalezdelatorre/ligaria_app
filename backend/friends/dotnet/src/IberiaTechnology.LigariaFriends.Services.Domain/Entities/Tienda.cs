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

/// <summary>Pista que un club alquila por turnos.</summary>
public class Pista
{
    public Guid Id { get; set; }
    public Guid ComercioId { get; set; }
    public string Nombre { get; set; } = null!;
    public string Deporte { get; set; } = "Pádel";
    public bool Cubierta { get; set; }
    public decimal PrecioHora { get; set; }
    public bool Activa { get; set; } = true;
    /// <summary>Minutos que dura cada reserva: 60 o 90.</summary>
    public int DuracionMin { get; set; } = 60;
    /// <summary>Solo si la pista está en un sitio distinto al del club.</summary>
    public double? Latitud { get; set; }
    public double? Longitud { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Comercio Comercio { get; set; } = null!;
}

/// <summary>Un turno de pista reservado, por un usuario desde la app o apuntado por el club.</summary>
public class Reserva
{
    public Guid Id { get; set; }
    public Guid PistaId { get; set; }
    public Guid UsuarioId { get; set; }
    public DateTimeOffset Inicio { get; set; }
    public DateTimeOffset Fin { get; set; }
    /// <summary>Precio en el momento de reservar.</summary>
    public decimal Precio { get; set; }
    public OrigenReserva Origen { get; set; } = OrigenReserva.App;
    /// <summary>A nombre de quién, en las reservas que apunta el club.</summary>
    public string? NombreCliente { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Pista Pista { get; set; } = null!;
    public List<ReservaBloque> Bloques { get; set; } = [];
}

/// <summary>Media hora ocupada por una reserva. Su clave (pista, inicio) impide en la base de datos que dos reservas se solapen.</summary>
public class ReservaBloque
{
    public Guid PistaId { get; set; }
    public DateTimeOffset Inicio { get; set; }
    public Guid ReservaId { get; set; }
}

/// <summary>Tramo semanal de una pista: precio por hora y si se puede reservar. Las horas son locales del club, en minutos desde medianoche.</summary>
public class FranjaPista
{
    public Guid Id { get; set; }
    public Guid PistaId { get; set; }
    public int DiaSemana { get; set; }   // 1 = lunes … 7 = domingo
    public int DesdeMin { get; set; }
    public int HastaMin { get; set; }
    public decimal PrecioHora { get; set; }
    public bool Disponible { get; set; } = true;
}

/// <summary>Tarifa del club: plantilla de precio que se aplica a los días y horas indicados de una o varias pistas. Las horas son locales, en minutos desde medianoche.</summary>
public class TarifaClub
{
    public Guid Id { get; set; }
    public Guid ComercioId { get; set; }
    public string Nombre { get; set; } = "";
    /// <summary>Días a los que aplica, como máscara de bits: 1 = lunes … 64 = domingo.</summary>
    public int Dias { get; set; }
    public int DesdeMin { get; set; }
    public int HastaMin { get; set; }
    public decimal PrecioHora { get; set; }
    public bool Disponible { get; set; } = true;
    public int Orden { get; set; }
    /// <summary>Deporte al que aplica («Pádel», «Tenis», «Pickleball»); nulo = todos los deportes del club.</summary>
    public string? Deporte { get; set; }
}

/// <summary>Cambio para una fecha concreta (festivo, mantenimiento, torneo o precio especial). Manda sobre la franja.</summary>
public class ExcepcionPista
{
    public Guid Id { get; set; }
    public Guid PistaId { get; set; }
    public DateOnly Fecha { get; set; }
    public int DesdeMin { get; set; }
    public int HastaMin { get; set; }
    public bool Disponible { get; set; }
    public decimal? PrecioHora { get; set; }
    public string? Motivo { get; set; }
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
