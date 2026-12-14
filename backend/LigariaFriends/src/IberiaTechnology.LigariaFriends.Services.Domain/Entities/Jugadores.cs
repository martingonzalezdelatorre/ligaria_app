using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

public class Jugador
{
    public Guid Id { get; set; }
    public Guid? UsuarioId { get; set; }
    public Guid? OrganizacionId { get; set; }
    public string Nombre { get; set; } = null!;
    public string? Apellidos { get; set; }
    public DateOnly? FechaNacimiento { get; set; }
    public GeneroTipo? Genero { get; set; }
    public string? Nivel { get; set; }
    public ManoTipo? ManoDominante { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Usuario? Usuario { get; set; }
    public Organizacion? Organizacion { get; set; }
}

public class TutorJugador
{
    public Guid TutorUsuarioId { get; set; }
    public Guid JugadorId { get; set; }
    public string? Parentesco { get; set; }
    public Usuario Tutor { get; set; } = null!;
    public Jugador Jugador { get; set; } = null!;
}

public class Equipo
{
    public Guid Id { get; set; }
    public Guid OrganizacionId { get; set; }
    public string Nombre { get; set; } = null!;
    public EquipoTipo Tipo { get; set; } = EquipoTipo.Equipo;
    public DeporteTipo Deporte { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Organizacion Organizacion { get; set; } = null!;
    public ICollection<EquipoMiembro> Miembros { get; set; } = new List<EquipoMiembro>();
}

public class EquipoMiembro
{
    public Guid EquipoId { get; set; }
    public Guid JugadorId { get; set; }
    public bool Capitan { get; set; }
    public DateOnly FechaAlta { get; set; }
    public Equipo Equipo { get; set; } = null!;
    public Jugador Jugador { get; set; } = null!;
}

public class EntrenadorEquipo
{
    public Guid EquipoId { get; set; }
    public Guid UsuarioId { get; set; }
    public Equipo Equipo { get; set; } = null!;
    public Usuario Usuario { get; set; } = null!;
}
