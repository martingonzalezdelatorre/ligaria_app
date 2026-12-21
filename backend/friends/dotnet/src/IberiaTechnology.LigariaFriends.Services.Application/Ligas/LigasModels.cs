namespace IberiaTechnology.LigariaFriends.Services.Application.Ligas;

public sealed record LigaDto(Guid Id, Guid GrupoId, string Nombre, string Deporte, string Modalidad, string Estado,
    int SetsParaGanar, int Participantes, int Partidos, int PartidosJugados, Guid CreadoPor, int PuntosJuego = 11);
public sealed record ParticipanteDto(Guid Id, string Nombre);
public sealed record PartidoLigaDto(Guid Id, int Ronda, Guid LocalId, string LocalNombre, Guid VisitanteId, string VisitanteNombre,
    string Estado, string? Ganador, string? Resultado, DateTimeOffset? FechaHora, string? Lugar, string? Incidencia = null, bool IncidenciaJustificada = false);
public sealed record FilaClasificacionDto(Guid ParticipanteId, string Nombre, int Pj, int Pg, int Pp, int SetsFavor, int SetsContra,
    int DifSets, int JuegosFavor, int JuegosContra, int DifJuegos, int Puntos);

public sealed record CrearLigaRequest(string Nombre, string Deporte, string Modalidad, int SetsParaGanar, int? PuntosJuego = null);
public sealed record AgregarParticipanteRequest(string Nombre, List<Guid>? Usuarios);
public sealed record CrearPartidoRequest(Guid LocalId, Guid VisitanteId, DateTimeOffset? FechaHora, string? Lugar);
public sealed record SetRequest(int Local, int Visitante, int? TbLocal, int? TbVisitante);
/// <param name="Incidencia">INCOMPARECENCIA o ABANDONO (solo pickleball); vacío si el partido se jugó entero.</param>
/// <param name="Ausente">LOCAL o VISITANTE: quien no se presentó o abandonó.</param>
public sealed record RegistrarResultadoRequest(List<SetRequest>? Sets, string? Incidencia = null, string? Ausente = null, bool Justificada = false);
public sealed record GuardarPuntosRequest(string Puntos);
public sealed record CalendarioDto(int Partidos);
