namespace IberiaTechnology.Ligariaia.Services.Application.Auth;

public sealed record LoginRequest(string Email, string Password);

/// <param name="Perfil">escuela | ayuntamiento | organizador (alta autoservicio). Nulo = alta por invitación.</param>
/// <param name="TerminosVersion">Versión de los términos que aceptó la persona en la web; el momento lo pone el servidor.</param>
/// <param name="InvitacionToken">Token del enlace del correo de invitación; sin él no se aplica ninguna invitación pendiente.</param>
public sealed record RegistroRequest(string Email, string Password, string? Nombre, string? Apellidos, string? Perfil, string? Entidad, string? TerminosVersion = null, string? InvitacionToken = null);

public sealed record CambiarPasswordRequest(string PasswordActual, string PasswordNueva);

public sealed record TokenResponse(string AccessToken, DateTimeOffset ExpiraEn);

public sealed record PertenenciaDto(Guid? OrganizacionId, string? Organizacion, string? OrganizacionTipo, string Rol, bool Coorganizador = false);

public sealed record PerfilResponse(Guid Id, string Email, string? Nombre, string? Apellidos, IReadOnlyList<PertenenciaDto> Pertenencias);

/// <summary>Error de negocio de autenticación con su código HTTP.</summary>
public sealed class AuthException(string codigo, string mensaje, int status) : Exception(mensaje)
{
    public string Codigo { get; } = codigo;
    public int Status { get; } = status;
}

public sealed record SolicitarResetRequest(string Email);

public sealed record RestablecerPasswordRequest(string Email, string Token, string PasswordNueva);
