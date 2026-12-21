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

/// <summary>Envía por correo la invitación a un grupo (enlace a la app con el código del grupo).</summary>
public interface IInvitacionGrupoNotifier
{
    Task EnviarAsync(string destino, string grupo, string invitador, string enlace, CancellationToken ct);
}

/// <summary>Envía por correo un aviso de la bandeja (los que el usuario tiene activados por email).</summary>
public interface INotificacionEmailSender
{
    /// <summary>false si no hay SMTP configurado: el worker no consume intentos mientras tanto.</summary>
    bool Disponible { get; }
    Task EnviarAsync(string destino, string titulo, string cuerpo, CancellationToken ct);
}

public interface IVerificacionCorreoNotifier
{
    Task EnviarAsync(IberiaTechnology.LigariaFriends.Services.Domain.Entities.Usuario usuario, string token, CancellationToken ct);
}
