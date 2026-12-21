using IberiaTechnology.LigariaFriends.Services.Domain.Enums;

namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

/// <summary>Liga de un grupo (todos contra todos). La gestiona el administrador del grupo.</summary>
public class Liga
{
    public Guid Id { get; set; }
    public Guid GrupoId { get; set; }
    public string Nombre { get; set; } = null!;
    public Deporte Deporte { get; set; }
    public Modalidad Modalidad { get; set; }
    public LigaEstado Estado { get; set; } = LigaEstado.Borrador;
    public int SetsParaGanar { get; set; } = 2;
    /// <summary>Puntos a los que se juega cada juego de pickleball: 11, 15 o 21.</summary>
    public int PuntosJuego { get; set; } = 11;
    public int PuntosVictoria { get; set; } = 3;
    public Guid CreadoPor { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Grupo Grupo { get; set; } = null!;
}

/// <summary>Un jugador (INDIVIDUAL) o una pareja (PAREJAS) dentro de una liga.</summary>
public class Participante
{
    public Guid Id { get; set; }
    public Guid LigaId { get; set; }
    public string Nombre { get; set; } = null!;
    public DateTimeOffset CreatedAt { get; set; }
    public Liga Liga { get; set; } = null!;
    public List<ParticipanteJugador> Jugadores { get; set; } = [];
}

public class ParticipanteJugador
{
    public Guid ParticipanteId { get; set; }
    public Guid LigaId { get; set; }      // nadie juega en dos participantes de la misma liga
    public Guid UsuarioId { get; set; }
    public Participante Participante { get; set; } = null!;
}

public class Partido
{
    public Guid Id { get; set; }
    public Guid LigaId { get; set; }
    public int Ronda { get; set; } = 1;
    public Guid LocalId { get; set; }
    public Guid VisitanteId { get; set; }
    public DateTimeOffset? FechaHora { get; set; }
    public string? Lugar { get; set; }
    public PartidoEstado Estado { get; set; } = PartidoEstado.Programado;
    public Lado? Ganador { get; set; }
    /// <summary>W.O. o abandono del lado que no gana (ligas de pickleball); nulo si el partido se jugó entero.</summary>
    public Incidencia? Incidencia { get; set; }
    public bool IncidenciaJustificada { get; set; }
    public DateTimeOffset? ResultadoAt { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Liga Liga { get; set; } = null!;
    public Participante Local { get; set; } = null!;
    public Participante Visitante { get; set; } = null!;
    public List<SetPartido> Sets { get; set; } = [];
}

public class SetPartido
{
    public Guid PartidoId { get; set; }
    public int Numero { get; set; }
    public int JuegosLocal { get; set; }
    public int JuegosVisitante { get; set; }
    public int? TiebreakLocal { get; set; }
    public int? TiebreakVisitante { get; set; }
}

/// <summary>Secuencia punto a punto («L» / «V») de un partido ya jugado, para las estadísticas.</summary>
public class ResultadoPuntos
{
    public Guid PartidoId { get; set; }
    public string Puntos { get; set; } = null!;
    public int PuntosLocal { get; set; }
    public int PuntosVisitante { get; set; }
    public Guid RegistradoPor { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
}
