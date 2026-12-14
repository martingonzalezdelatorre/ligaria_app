using IberiaTechnology.LigariaFriends.Services.Domain.Entities;

namespace IberiaTechnology.LigariaFriends.Services.Application.Abstractions;

public interface IPasswordHasher
{
    string Hash(string password);
    /// <summary>Verifica la contraseña; needsRehash indica que el hash debe regenerarse con parámetros más actuales.</summary>
    bool Verify(string hash, string password, out bool needsRehash);
}

public sealed record AccessToken(string Value, DateTimeOffset ExpiresAt);

public interface ITokenService
{
    AccessToken Create(Usuario usuario, IEnumerable<string> roles);
}

/// <summary>Envía al usuario el enlace/token para restablecer su contraseña.</summary>
public interface IPasswordResetNotifier
{
    Task EnviarAsync(Usuario usuario, string token, CancellationToken ct);
}
