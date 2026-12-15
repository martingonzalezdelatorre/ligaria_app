using IberiaTechnology.Ligariaia.Services.Domain.Enums;
namespace IberiaTechnology.Ligariaia.Services.Domain.Entities;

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
    public CompeticionVisibilidad Visibilidad { get; set; } = CompeticionVisibilidad.Publica;
    public short PuntosVictoria { get; set; } = 3;
    public short PuntosEmpate { get; set; } = 1;
    public short PuntosDerrota { get; set; }
    /// <summary>Criterios separados por comas: ENFRENTAMIENTO, DIF_PARTIDOS, DIF_SETS, DIF_JUEGOS.</summary>
    public string Desempate { get; set; } = "DIF_PARTIDOS,DIF_SETS,DIF_JUEGOS";
    public short? JuegosPorSet { get; set; }
    public short? SetsPorPartido { get; set; }
    public bool SuperTiebreak { get; set; }
    /// <summary>Categoría de edad exigida a los equipos (mismos códigos que Equipo.Categoria); nulo = sin restricción.</summary>
    public string? CategoriaEquipo { get; set; }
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
    /// <summary>true si la escuela fue invitada por el organizador (no es la organizadora ni pidió entrar).</summary>
    public bool Invitada { get; set; }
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
    /// <summary>Grupo asignado en formato MIXTO.</summary>
    public short? Grupo { get; set; }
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
    public JornadaFase Fase { get; set; } = JornadaFase.Liga;
    /// <summary>Grupo de la fase de liga en formato MIXTO; nulo si no hay grupos.</summary>
    public short? Grupo { get; set; }
    /// <summary>Eliminatoria: número de emparejamientos de la ronda (incluye pases directos).</summary>
    public short? Llaves { get; set; }
    public Categoria Categoria { get; set; } = null!;
    public ICollection<Encuentro> Encuentros { get; set; } = new List<Encuentro>();
}

public class Encuentro
{
    public Guid Id { get; set; }
    public Guid JornadaId { get; set; }
    public Guid LocalInscripcionId { get; set; }
    /// <summary>Nulo en un pase directo (bye) de eliminatoria.</summary>
    public Guid? VisitanteInscripcionId { get; set; }
    /// <summary>Eliminatoria: posición del emparejamiento en el cuadro.</summary>
    public short? Llave { get; set; }
    public string? Sede { get; set; }
    public string? PistaTexto { get; set; }
    public Guid? PistaId { get; set; }
    public DateTimeOffset? FechaHora { get; set; }
    public EncuentroEstado Estado { get; set; } = EncuentroEstado.Programado;
    public short PuntosLocal { get; set; }
    public short PuntosVisitante { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Jornada Jornada { get; set; } = null!;
    public Inscripcion LocalInscripcion { get; set; } = null!;
    public Inscripcion? VisitanteInscripcion { get; set; }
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
