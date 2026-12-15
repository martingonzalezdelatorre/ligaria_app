namespace IberiaTechnology.Ligariaia.Services.Application.Ligas;

// Los nombres de propiedad coinciden con las columnas de las vistas de Supabase (en camelCase).
public sealed record LigaDto(
    Guid Id, string Nombre, string Estado, Guid OrganizacionId, string DeporteId, string Deporte, string Tipo,
    DateOnly? FechaInicio, DateOnly? FechaFin, DateTimeOffset CreatedAt, string Visibilidad,
    int PuntosVictoria, int PuntosEmpate, int PuntosDerrota, string Formato, string Desempate,
    int? JuegosPorSet, int? SetsPorPartido, bool SuperTiebreak, string? CategoriaEquipo);

public sealed record LigaAbiertaDto(Guid CompeticionId, string Nombre, string DeporteId, string Deporte, string Organizadora, string Visibilidad, string? CategoriaEquipo);

public sealed record CategoriaLigaDto(Guid CompeticionId, Guid CategoriaId, string Nombre, string? Genero, int? EdadMin, int? EdadMax, string? Nivel);
public sealed record InscripcionDto(Guid InscripcionId, Guid CompeticionId, Guid EquipoId, string Equipo, Guid OrganizacionId, string Escuela, string Estado, DateTimeOffset Fecha, Guid CategoriaId, string Categoria);

public sealed record InvitacionLigaDto(Guid CompeticionId, Guid OrganizacionId, string Escuela, string? Ciudad, string Estado);
public sealed record MiInvitacionDto(Guid CompeticionId, Guid OrganizacionId, string Escuela, string Nombre, string DeporteId, string Deporte, string Organizadora);
public sealed record EscuelaInvitableDto(Guid OrganizacionId, string Nombre, string? Ciudad);
public sealed record OrganizadorLigaDto(Guid? UsuarioId, string Email, string? Nombre, bool Pendiente);
public sealed record UsuarioOrganizadorDto(Guid UsuarioId, string Email, string Nombre);

public sealed record CrearLigaRequest(
    string Nombre, string Deporte, string Tipo, DateOnly? FechaInicio, DateOnly? FechaFin, string? Visibilidad,
    int? PuntosVictoria, int? PuntosEmpate, int? PuntosDerrota, string? Formato,
    int? JuegosPorSet, int? SetsPorPartido, bool? SuperTiebreak, string? CategoriaEquipo);
public sealed record EditarLigaRequest(string Nombre, DateOnly? FechaInicio, DateOnly? FechaFin);
public sealed record MarcadorRequest(int Juegos, int Sets, bool SuperTiebreak);
public sealed record PuntuacionRequest(int Victoria, int Empate, int Derrota);
public sealed record CategoriaEquipoLigaRequest(string Categoria);
public sealed record DesempateRequest(List<string> Criterios);

public sealed record CrearCategoriaRequest(string Nombre, string? Genero, int? EdadMin, int? EdadMax, string? Nivel);
public sealed record InscribirRequest(Guid EquipoId, Guid? CategoriaId);
public sealed record ResolverRequest(bool Aceptar);
public sealed record InvitarEscuelaRequest(Guid OrganizacionId);
public sealed record ResponderInvitacionRequest(bool Aceptar);
public sealed record EmailRequest(string Email);
