namespace IberiaTechnology.Ligariaia.Services.Application.Entrenos;

// Los nombres de las propiedades siguen las columnas de las vistas de Supabase (en camelCase).
public sealed record EntrenoDto(Guid EntrenoId, Guid EquipoId, string Equipo, Guid OrganizacionId, DateTimeOffset Fecha, int? DuracionMin, string? Lugar, string? Notas);
public sealed record EntrenoRequest(Guid EquipoId, DateTimeOffset FechaHora, int? DuracionMin, string? Lugar, string? Notas);

public sealed record ConvocatoriaDto(
    Guid EncuentroId, Guid EquipoId, string Equipo, Guid JugadorId, string NombreMostrado,
    bool Convocado, bool? Asiste, bool EsMio, bool PuedeResponder, bool Gestiona);
public sealed record ResponderConvocatoriaRequest(Guid JugadorId, bool Asiste);
public sealed record ConvocarRequest(Guid EquipoId, List<Guid>? Jugadores);
