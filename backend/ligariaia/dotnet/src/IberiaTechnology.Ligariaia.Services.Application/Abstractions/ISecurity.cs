using IberiaTechnology.Ligariaia.Services.Domain.Entities;

namespace IberiaTechnology.Ligariaia.Services.Application.Abstractions;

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
public interface IBienvenidaNotifier
{
    Task EnviarAsync(string email, string? nombre, string entidad, CancellationToken ct);
}

public interface IPasswordResetNotifier
{
    Task EnviarAsync(Usuario usuario, string token, CancellationToken ct);
}

/// <summary>Envía a una madre, padre o tutor la invitación para crear su cuenta y ver a sus hijos.</summary>
public interface IInvitacionFamiliaNotifier
{
    /// <returns>true si el correo salió.</returns>
    Task<bool> EnviarAsync(string email, string? nombre, string escuela, IReadOnlyList<string> hijos, CancellationToken ct);
}

/// <summary>Envía por correo un aviso de la bandeja (los que el usuario tiene activados por email).</summary>
public interface INotificacionEmailSender
{
    /// <summary>false si no hay SMTP configurado: el worker no consume intentos mientras tanto.</summary>
    bool Disponible { get; }
    Task EnviarAsync(string destino, string titulo, string cuerpo, CancellationToken ct);
}

/// <summary>
/// Prueba de que quien se registra es dueño del buzón al que se envió una invitación: el correo de invitación lleva un
/// token que solo puede calcular el servidor (HMAC con su clave secreta). Sin él, el alta no aplica ninguna invitación.
/// </summary>
public interface IInvitacionTokens
{
    string Crear(string email);
    bool Valido(string email, string? token);
}

/// <summary>Avisa por correo a quien aún no tiene cuenta de que lo han invitado, con el enlace que lleva el token.</summary>
public interface IInvitacionNotifier
{
    /// <param name="descripcion">Qué se le invita a ser, p. ej. «entrenador/a» u «organizador/a de la liga Primavera».</param>
    /// <returns>true si el correo salió.</returns>
    Task<bool> EnviarAsync(string email, string escuela, string descripcion, CancellationToken ct);
}
