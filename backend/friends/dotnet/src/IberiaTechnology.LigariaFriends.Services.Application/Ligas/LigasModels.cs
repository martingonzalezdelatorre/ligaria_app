namespace IberiaTechnology.LigariaFriends.Services.Application.Ligas;

public sealed record LigaDto(Guid Id, Guid GrupoId, string Nombre, string Deporte, string Modalidad, string Estado,
    int SetsParaGanar, int Participantes, int Partidos, int PartidosJugados, Guid CreadoPor);
public sealed record ParticipanteDto(Guid Id, string Nombre);
public sealed record PartidoLigaDto(Guid Id, int Ronda, Guid LocalId, string LocalNombre, Guid VisitanteId, string VisitanteNombre,
    string Estado, string? Ganador, string? Resultado, DateTimeOffset? FechaHora, string? Lugar);
public sealed record FilaClasificacionDto(Guid ParticipanteId, string Nombre, int Pj, int Pg, int Pp, int SetsFavor, int SetsContra,
    int DifSets, int JuegosFavor, int JuegosContra, int DifJuegos, int Puntos);

public sealed record CrearLigaRequest(string Nombre, string Deporte, string Modalidad, int SetsParaGanar);
public sealed record AgregarParticipanteRequest(string Nombre, List<Guid>? Usuarios);
public sealed record CrearPartidoRequest(Guid LocalId, Guid VisitanteId, DateTimeOffset? FechaHora, string? Lugar);
public sealed record SetRequest(int Local, int Visitante, int? TbLocal, int? TbVisitante);
public sealed record RegistrarResultadoRequest(List<SetRequest>? Sets);
public sealed record GuardarPuntosRequest(string Puntos);
public sealed record CalendarioDto(int Partidos);
