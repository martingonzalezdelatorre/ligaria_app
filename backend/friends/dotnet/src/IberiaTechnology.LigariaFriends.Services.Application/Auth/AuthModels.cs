namespace IberiaTechnology.LigariaFriends.Services.Application.Auth;

public sealed record LoginRequest(string Email, string Password);

/// <param name="NombreClub">Si viene, la cuenta es de un club: se crea su comercio de tipo club.</param>
/// <param name="NombreTienda">Si viene, la cuenta es de tipo tienda y se crea su comercio con ese nombre.</param>
public sealed record RegistroRequest(string Email, string Password, string? Nombre, string? Apellidos, string? NombreTienda, string? NombreClub = null);

public sealed record CambiarPasswordRequest(string PasswordActual, string PasswordNueva);

public sealed record TokenResponse(string AccessToken, DateTimeOffset ExpiraEn);

/// <param name="TipoCuenta">JUGADOR o TIENDA: decide qué parte de la app se muestra al entrar.</param>
public sealed record PerfilResponse(Guid Id, string Email, string? Nombre, string? Apellidos, string TipoCuenta);

/// <summary>Error de negocio de autenticación con su código HTTP.</summary>
public sealed class AuthException(string codigo, string mensaje, int status) : Exception(mensaje)
{
    public string Codigo { get; } = codigo;
    public int Status { get; } = status;
}

public sealed record SolicitarResetRequest(string Email);

public sealed record RestablecerPasswordRequest(string Email, string Token, string PasswordNueva);
