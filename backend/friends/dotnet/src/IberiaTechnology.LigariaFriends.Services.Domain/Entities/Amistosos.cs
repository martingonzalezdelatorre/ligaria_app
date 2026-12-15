using IberiaTechnology.LigariaFriends.Services.Domain.Enums;

namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

/// <summary>Partido suelto, de un grupo (<c>GrupoId</c>) o entre amigos sin grupo (<c>GrupoId</c> nulo).</summary>
public class Amistoso
{
    public Guid Id { get; set; }
    public Guid? GrupoId { get; set; }
    public Deporte Deporte { get; set; } = Deporte.Padel;
    public int SetsParaGanar { get; set; } = 2;
    public DateTimeOffset? FechaHora { get; set; }
    public string? Lugar { get; set; }
    public PartidoEstado Estado { get; set; } = PartidoEstado.Programado;
    public Lado? Ganador { get; set; }
    public Guid CreadoPor { get; set; }
    public DateTimeOffset? ResultadoAt { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public List<AmistosoJugador> Jugadores { get; set; } = [];
    public List<SetAmistoso> Sets { get; set; } = [];
}

public class AmistosoJugador
{
    public Guid AmistosoId { get; set; }
    public Guid UsuarioId { get; set; }
    public Lado Lado { get; set; }
    public Usuario Usuario { get; set; } = null!;
}

public class SetAmistoso
{
    public Guid AmistosoId { get; set; }
    public int Numero { get; set; }
    public int JuegosLocal { get; set; }
    public int JuegosVisitante { get; set; }
}

public class ResultadoPuntosAmistoso
{
    public Guid AmistosoId { get; set; }
    public string Puntos { get; set; } = null!;
    public int PuntosLocal { get; set; }
    public int PuntosVisitante { get; set; }
    public Guid RegistradoPor { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
}

/// <summary>Un jugador confirma el resultado de un amistoso (<c>AmistosoId</c>) o de un partido de liga (<c>PartidoId</c>).</summary>
public class ResultadoConfirmacion
{
    public Guid Id { get; set; }
    public Guid? AmistosoId { get; set; }
    public Guid? PartidoId { get; set; }
    public Guid UsuarioId { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
}

/// <summary>Un jugador autoriza borrar un partido con resultado; se borra cuando lo autorizan todos.</summary>
public class BorradoAutorizacion
{
    public Guid Id { get; set; }
    public Guid? AmistosoId { get; set; }
    public Guid? PartidoId { get; set; }
    public Guid UsuarioId { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
}

/// <summary>Tanteo en directo de un partido que se está puntuando (JSON del tanteador de la app).</summary>
public class MarcadorVivo
{
    public Guid Id { get; set; }
    public Guid? GrupoId { get; set; }
    public Guid? AmistosoId { get; set; }
    public Guid? PartidoId { get; set; }
    public string Estado { get; set; } = null!;
    public Guid? ActualizadoPor { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
}
