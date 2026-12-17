namespace IberiaTechnology.Ligariaia.Services.Application.Escuela;

public sealed record JugadorDto(Guid Id, string Nombre, string Apellidos, DateOnly? FechaNacimiento);
public sealed record CrearJugadorRequest(string Nombre, string? Apellidos, DateOnly FechaNacimiento);

public sealed record EquipoDto(Guid Id, string Nombre, string Deporte, string? Categoria);
public sealed record CrearEquipoRequest(string Nombre, string Deporte, string? Categoria);
public sealed record CategoriaEquipoRequest(string Categoria);
/// <summary>Categoría nula = no se cambia.</summary>
public sealed record ActualizarEquipoRequest(string Nombre, string? Categoria);

public sealed record MiembroDto(Guid JugadorId, string Nombre, string Apellidos);
public sealed record AnadirJugadorRequest(Guid JugadorId);
public sealed record AsignarEntrenadorRequest(Guid UsuarioId);

public sealed record UsuarioOrgDto(Guid UsuarioId, string Email, string Nombre, string Rol);
public sealed record InvitarRequest(string Email, string Rol, Guid? JugadorId);
