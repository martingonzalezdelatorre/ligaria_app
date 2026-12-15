using System.Security.Cryptography;
using System.Text;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

/// <summary>
/// Token de invitación = HMAC-SHA256 del correo con la clave secreta de la API. No se guarda nada: el servidor lo recalcula
/// al reenviar el correo y al validar el alta. Quien no tenga el correo de invitación no puede conocerlo ni adivinarlo.
/// </summary>
public sealed class HmacInvitacionTokens(IOptions<JwtOptions> options) : IInvitacionTokens
{
    public string Crear(string email) => Convert.ToBase64String(Calcular(email)).TrimEnd('=').Replace('+', '-').Replace('/', '_');

    public bool Valido(string email, string? token) =>
        !string.IsNullOrWhiteSpace(token) && CryptographicOperations.FixedTimeEquals(
            Encoding.UTF8.GetBytes(Crear(email)), Encoding.UTF8.GetBytes(token.Trim()));

    private byte[] Calcular(string email)
    {
        // La clave de firma del JWT sirve de semilla; el prefijo separa este uso del de los tokens de sesión.
        using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(options.Value.Key));
        return hmac.ComputeHash(Encoding.UTF8.GetBytes("invitacion:" + (email ?? "").Trim().ToLowerInvariant()));
    }
}
