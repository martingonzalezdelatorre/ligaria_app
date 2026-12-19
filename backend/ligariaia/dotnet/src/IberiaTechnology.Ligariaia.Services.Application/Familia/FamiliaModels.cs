namespace IberiaTechnology.Ligariaia.Services.Application.Familia;

// Nombres de propiedad = columnas de las vistas de Supabase (camelCase).
public sealed record MiEquipoDto(Guid EquipoId, string Equipo, Guid OrganizacionId, string Organizacion, string Rol, Guid? CompeticionId, string? Competicion);
public sealed record FichaDto(Guid JugadorId, Guid? OrganizacionId, string? Organizacion, string Nombre, string Apellidos, DateOnly? FechaNacimiento,
    string? Genero, string? Nivel, string? ManoDominante, string Relacion);
public sealed record JugadorMioDto(Guid EquipoId, Guid JugadorId, string Nombre, string Relacion);
public sealed record TutorDto(Guid JugadorId, Guid? UsuarioId, string Nombre, string Email, string? Telefono, string? Parentesco, string Estado);

public sealed record TutorNuevoRequest(string? Nombre, string? Parentesco, string? Email, string? Telefono);
public sealed record CrearJugadorConTutoresRequest(string Nombre, string? Apellidos, DateOnly FechaNacimiento, List<TutorNuevoRequest>? Tutores);
public sealed record EditarTutorPendienteRequest(string EmailActual, TutorNuevoRequest Tutor);
public sealed record ConsultaTutoresRequest(List<Guid>? Jugadores);
public sealed record InvitacionesFamiliaRequest(List<string>? Emails);
/// <summary>Alta o edición de un hijo. En la edición, Genero/Nivel/ManoDominante: null = no se tocan, "" = se borran.</summary>
public sealed record HijoRequest(string Nombre, string? Apellidos, DateOnly FechaNacimiento, string? Parentesco,
    string? Genero = null, string? Nivel = null, string? ManoDominante = null);
public sealed record InvitacionesFamiliaResultado(bool Ok, List<string> Fallidos);
