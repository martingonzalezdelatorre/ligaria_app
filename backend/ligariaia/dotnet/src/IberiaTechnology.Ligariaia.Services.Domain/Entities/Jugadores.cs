using IberiaTechnology.Ligariaia.Services.Domain.Enums;
namespace IberiaTechnology.Ligariaia.Services.Domain.Entities;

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
    /// <summary>BENJAMIN | ALEVIN | INFANTIL | CADETE | JUNIOR | ABSOLUTO | VETERANOS (nulo = admite a cualquiera).</summary>
    public string? Categoria { get; set; }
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

/// <summary>Sesión de entrenamiento que el entrenador asigna a su equipo.</summary>
public class Entreno
{
    public Guid Id { get; set; }
    public Guid EquipoId { get; set; }
    public Guid? CreadoPor { get; set; }
    public DateTimeOffset FechaHora { get; set; }
    public short? DuracionMin { get; set; }
    public string? Lugar { get; set; }
    public string? Notas { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Equipo Equipo { get; set; } = null!;
}

/// <summary>Convocatoria de un jugador a un partido: la fija el entrenador y la confirma la familia.</summary>
public class Convocatoria
{
    public Guid EncuentroId { get; set; }
    public Guid JugadorId { get; set; }
    public Guid EquipoId { get; set; }
    public bool Convocado { get; set; }
    /// <summary>Nulo: sin responder.</summary>
    public bool? Asiste { get; set; }
    public Guid? RespondidoPor { get; set; }
    public DateTimeOffset? RespondidoAt { get; set; }
    public Encuentro Encuentro { get; set; } = null!;
    public Jugador Jugador { get; set; } = null!;
    public Equipo Equipo { get; set; } = null!;
}

/// <summary>Registro de que la madre, padre o tutor autoriza el tratamiento de los datos de un menor (RGPD).</summary>
public class ConsentimientoTutor
{
    public Guid JugadorId { get; set; }
    public Guid? TutorUsuarioId { get; set; }
    public DateTimeOffset OtorgadoEn { get; set; }
    public DateTimeOffset? RetiradoEn { get; set; }
    public string VersionTexto { get; set; } = "2026-12";
    public Jugador Jugador { get; set; } = null!;
}
