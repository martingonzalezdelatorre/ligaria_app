using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

public class Competicion
{
    public Guid Id { get; set; }
    public Guid OrganizacionId { get; set; }
    public Guid OrganizadorId { get; set; }
    public string Nombre { get; set; } = null!;
    public CompeticionTipo Tipo { get; set; }
    public DeporteTipo Deporte { get; set; }
    public CompeticionFormato Formato { get; set; } = CompeticionFormato.Liga;
    public CompeticionEstado Estado { get; set; } = CompeticionEstado.Borrador;
    public DateOnly? FechaInicio { get; set; }
    public DateOnly? FechaFin { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Organizacion Organizacion { get; set; } = null!;
    public Usuario Organizador { get; set; } = null!;
    public ICollection<Categoria> Categorias { get; set; } = new List<Categoria>();
    public ICollection<CompeticionOrg> Organizaciones { get; set; } = new List<CompeticionOrg>();
}

public class CompeticionOrg
{
    public Guid CompeticionId { get; set; }
    public Guid OrganizacionId { get; set; }
    public InvitacionEstado EstadoInvitacion { get; set; } = InvitacionEstado.Pendiente;
    public Competicion Competicion { get; set; } = null!;
    public Organizacion Organizacion { get; set; } = null!;
}

public class Categoria
{
    public Guid Id { get; set; }
    public Guid CompeticionId { get; set; }
    public string Nombre { get; set; } = null!;
    public GeneroTipo? Genero { get; set; }
    public short? EdadMin { get; set; }
    public short? EdadMax { get; set; }
    public string? Nivel { get; set; }
    public Competicion Competicion { get; set; } = null!;
    public ICollection<Inscripcion> Inscripciones { get; set; } = new List<Inscripcion>();
    public ICollection<Jornada> Jornadas { get; set; } = new List<Jornada>();
}

public class Inscripcion
{
    public Guid Id { get; set; }
    public Guid CategoriaId { get; set; }
    public Guid EquipoId { get; set; }
    public InscripcionEstado Estado { get; set; } = InscripcionEstado.Pendiente;
    public DateTimeOffset Fecha { get; set; }
    public Categoria Categoria { get; set; } = null!;
    public Equipo Equipo { get; set; } = null!;
}

public class Jornada
{
    public Guid Id { get; set; }
    public Guid CategoriaId { get; set; }
    public short Numero { get; set; }
    public DateOnly? Fecha { get; set; }
    public Categoria Categoria { get; set; } = null!;
    public ICollection<Encuentro> Encuentros { get; set; } = new List<Encuentro>();
}

public class Encuentro
{
    public Guid Id { get; set; }
    public Guid JornadaId { get; set; }
    public Guid LocalInscripcionId { get; set; }
    public Guid VisitanteInscripcionId { get; set; }
    public Guid? PistaId { get; set; }
    public DateTimeOffset? FechaHora { get; set; }
    public EncuentroEstado Estado { get; set; } = EncuentroEstado.Programado;
    public short PuntosLocal { get; set; }
    public short PuntosVisitante { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Jornada Jornada { get; set; } = null!;
    public Inscripcion LocalInscripcion { get; set; } = null!;
    public Inscripcion VisitanteInscripcion { get; set; } = null!;
    public Pista? Pista { get; set; }
    public ICollection<Partido> Partidos { get; set; } = new List<Partido>();
}

public class Partido
{
    public Guid Id { get; set; }
    public Guid EncuentroId { get; set; }
    public short Orden { get; set; }
    public PartidoTipo Tipo { get; set; }
    public LadoTipo? LadoGanador { get; set; }
    public Encuentro Encuentro { get; set; } = null!;
    public ICollection<PartidoJugador> Jugadores { get; set; } = new List<PartidoJugador>();
    public ICollection<SetPartido> Sets { get; set; } = new List<SetPartido>();
}

public class PartidoJugador
{
    public Guid PartidoId { get; set; }
    public Guid JugadorId { get; set; }
    public LadoTipo Lado { get; set; }
    public Partido Partido { get; set; } = null!;
    public Jugador Jugador { get; set; } = null!;
}

public class SetPartido
{
    public Guid Id { get; set; }
    public Guid PartidoId { get; set; }
    public short Numero { get; set; }
    public short JuegosLocal { get; set; }
    public short JuegosVisitante { get; set; }
    public short? TiebreakLocal { get; set; }
    public short? TiebreakVisitante { get; set; }
    public Partido Partido { get; set; } = null!;
}

/// <summary>Fila de la vista dbo.clasificacion (keyless).</summary>
public class Clasificacion
{
    public Guid CategoriaId { get; set; }
    public Guid InscripcionId { get; set; }
    public Guid EquipoId { get; set; }
    public int Pj { get; set; }
    public int Pg { get; set; }
    public int Pe { get; set; }
    public int Pp { get; set; }
    public int Favor { get; set; }
    public int Contra { get; set; }
    public int Puntos { get; set; }
}
