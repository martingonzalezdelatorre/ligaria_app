using IberiaTechnology.Ligariaia.Services.Domain.Enums;
namespace IberiaTechnology.Ligariaia.Services.Domain.Entities;

public class Organizacion
{
    public Guid Id { get; set; }
    public OrganizacionTipo Tipo { get; set; }
    public string Nombre { get; set; } = null!;
    public string? Ciudad { get; set; }
    public string? Cif { get; set; }
    public string? Direccion { get; set; }
    public string? CodigoPostal { get; set; }
    public string? Provincia { get; set; }
    public string? Telefono { get; set; }
    public string? EmailContacto { get; set; }
    public string? Web { get; set; }
    public bool Activa { get; set; } = true;
    /// <summary>Plan contratado. Por defecto Exento: las organizaciones ya existentes no se bloquean; el alta nueva fija Prueba.</summary>
    public PlanTipo Plan { get; set; } = PlanTipo.Exento;
    /// <summary>Fin de la prueba gratuita (solo plan Prueba).</summary>
    public DateTimeOffset? PruebaHasta { get; set; }
    /// <summary>Fin del periodo pagado (planes de pago).</summary>
    public DateTimeOffset? SuscripcionHasta { get; set; }
    /// <summary>Nota interna de facturación, visible solo para el administrador de la plataforma.</summary>
    public string? NotaFacturacion { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public ICollection<Sede> Sedes { get; set; } = new List<Sede>();
    public ICollection<Equipo> Equipos { get; set; } = new List<Equipo>();
    public ICollection<Jugador> Jugadores { get; set; } = new List<Jugador>();
}

/// <summary>Pago de suscripción registrado por el administrador de la plataforma (alta manual, sin pasarela).</summary>
public class PagoSuscripcion
{
    public Guid Id { get; set; }
    public Guid OrganizacionId { get; set; }
    public DateTimeOffset Fecha { get; set; }
    public PlanTipo Plan { get; set; }
    public decimal Importe { get; set; }
    public DateTimeOffset PeriodoDesde { get; set; }
    public DateTimeOffset PeriodoHasta { get; set; }
    public string? Referencia { get; set; }
    public Guid? RegistradoPor { get; set; }
    public Organizacion Organizacion { get; set; } = null!;
}

public class Sede
{
    public Guid Id { get; set; }
    public Guid OrganizacionId { get; set; }
    public string Nombre { get; set; } = null!;
    public string? Direccion { get; set; }
    public Organizacion Organizacion { get; set; } = null!;
    public ICollection<Pista> Pistas { get; set; } = new List<Pista>();
}

public class Pista
{
    public Guid Id { get; set; }
    public Guid SedeId { get; set; }
    public string Nombre { get; set; } = null!;
    public string? Superficie { get; set; }
    public DeporteTipo Deporte { get; set; }
    public Sede Sede { get; set; } = null!;
}
