using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;

public sealed class JwtOptions
{
    public const string Section = "Jwt";
    public string Issuer { get; set; } = "IberiaTechnology.LigariaFriends.Services";
    public string Audience { get; set; } = "IberiaTechnology.LigariaFriends.Services";
    /// <summary>Clave de firma (mínimo 32 caracteres). Va en user-secrets / variable de entorno, nunca en el repositorio.</summary>
    public string Key { get; set; } = "";
    public int ExpiresMinutes { get; set; } = 60;
}

public sealed class Pbkdf2PasswordHasher : IberiaTechnology.LigariaFriends.Services.Application.Abstractions.IPasswordHasher
{
    private readonly PasswordHasher<Usuario> _inner = new();
    private static readonly Usuario Nadie = new();

    public string Hash(string password) => _inner.HashPassword(Nadie, password);

    public bool Verify(string hash, string password, out bool needsRehash)
    {
        // Hashes bcrypt importados de Supabase ($2a$/$2b$/$2y$): se aceptan y se re-hashean a PBKDF2 en el primer login.
        if (hash.StartsWith("$2"))
        {
            needsRehash = true;
            try { return BCrypt.Net.BCrypt.Verify(password, hash); }
            catch (BCrypt.Net.SaltParseException) { return false; }
        }

        var r = _inner.VerifyHashedPassword(Nadie, hash, password);
        needsRehash = r == PasswordVerificationResult.SuccessRehashNeeded;
        return r != PasswordVerificationResult.Failed;
    }
}

public sealed class JwtTokenService(IOptions<JwtOptions> options, TimeProvider clock) : ITokenService
{
    public AccessToken Create(Usuario usuario, IEnumerable<string> roles)
    {
        var o = options.Value;
        var ahora = clock.GetUtcNow();
        var expira = ahora.AddMinutes(o.ExpiresMinutes);
        var claims = new List<Claim>
        {
            new(JwtRegisteredClaimNames.Sub, usuario.Id.ToString()),
            new(JwtRegisteredClaimNames.Email, usuario.Email),
            new(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString()),
        };
        if (!string.IsNullOrWhiteSpace(usuario.Nombre)) claims.Add(new Claim("name", usuario.Nombre));
        claims.AddRange(roles.Select(r => new Claim(ClaimTypes.Role, r)));

        var creds = new SigningCredentials(new SymmetricSecurityKey(Encoding.UTF8.GetBytes(o.Key)), SecurityAlgorithms.HmacSha256);
        var jwt = new JwtSecurityToken(o.Issuer, o.Audience, claims, ahora.UtcDateTime, expira.UtcDateTime, creds);
        return new AccessToken(new JwtSecurityTokenHandler().WriteToken(jwt), expira);
    }
}
