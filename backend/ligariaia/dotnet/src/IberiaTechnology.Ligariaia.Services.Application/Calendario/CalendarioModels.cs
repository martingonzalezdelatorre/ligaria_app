namespace IberiaTechnology.Ligariaia.Services.Application.Calendario;

public sealed record GenerarCalendarioRequest(DateOnly? Inicio, int? DiasEntreJornadas, int? Vueltas, int? Grupos, int? Individuales, int? Dobles);
public sealed record GenerarEliminatoriaRequest(DateOnly? Inicio, int? Individuales, int? Dobles);
public sealed record GenerarPlayoffRequest(int? Clasifican, DateOnly? Inicio, int? Individuales, int? Dobles);

// Los nombres coinciden con las columnas de las vistas de Supabase (en camelCase).
public sealed record EncuentroDto(
    Guid EncuentroId, Guid CompeticionId, Guid CategoriaId, int Jornada, DateOnly? JornadaFecha, DateTimeOffset? Fecha, string Estado,
    Guid LocalEquipoId, string Local, Guid VisitanteEquipoId, string Visitante, int? PartidosLocal, int? PartidosVisitante,
    string? Incomparecencia, string Categoria, string Fase, int? Grupo, int? Llaves, int? Llave, string? Sede, string? Pista);

public sealed record DescansoDto(Guid CompeticionId, int Jornada, Guid EquipoId, string Equipo, string? Categoria, int? Llave);

public sealed record FilaClasificacionDto(
    Guid CompeticionId, Guid CategoriaId, int Posicion, Guid EquipoId, string Equipo, string Escuela,
    int Pj, int Pg, int Pe, int Pp, int Puntos, int PartidosF, int PartidosC, int SetsF, int SetsC, int JuegosF, int JuegosC,
    string Categoria, int? Grupo, Guid InscripcionId);

public sealed record JugadorPartidoDto(string Lado, Guid JugadorId, string NombreMostrado);
public sealed record PartidoDetalleDto(int Orden, string Tipo, List<JugadorPartidoDto> Jugadores, List<int[]> Sets);
public sealed record DetalleEncuentroDto(string? Incomparecencia, List<PartidoDetalleDto> Partidos);

public sealed record PartidoResultado(int Orden, List<Guid>? Local, List<Guid>? Visitante, List<List<int>>? Sets);
public sealed record ResultadoRequest(string? Incomparecencia, List<PartidoResultado>? Partidos);

public sealed record ProgramarRequest(DateTimeOffset? FechaHora, string? Sede, string? Pista, string? Estado);
public sealed record EstadoEncuentroRequest(string Estado);
