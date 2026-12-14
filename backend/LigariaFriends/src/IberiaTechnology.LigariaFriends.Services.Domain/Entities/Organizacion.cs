using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

public class Organizacion
{
    public Guid Id { get; set; }
    public OrganizacionTipo Tipo { get; set; }
    public string Nombre { get; set; } = null!;
    public string? Ciudad { get; set; }
    public bool Activa { get; set; } = true;
    public DateTimeOffset CreatedAt { get; set; }
    public ICollection<Sede> Sedes { get; set; } = new List<Sede>();
    public ICollection<Equipo> Equipos { get; set; } = new List<Equipo>();
    public ICollection<Jugador> Jugadores { get; set; } = new List<Jugador>();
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
