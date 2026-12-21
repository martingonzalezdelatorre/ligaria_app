using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Auth;

/// <summary>Autenticación contra la tabla usuario de la propia base de datos.</summary>
public sealed class AuthService(IAppDbContext db, IPasswordHasher hasher, ITokenService tokens, IPasswordResetNotifier notifier, IVerificacionCorreoNotifier verificacion, TimeProvider clock)
{
    private const int MaxIntentos = 5;
    private static readonly TimeSpan Bloqueo = TimeSpan.FromMinutes(15);
    private static readonly Regex EmailRx = new(@"^[^@\s]+@[^@\s]+\.[^@\s]+$", RegexOptions.Compiled);
    // Hash de relleno para que el tiempo de respuesta no delate si el email existe.
    private string? _dummy;

    public async Task<TokenResponse> LoginAsync(LoginRequest req, CancellationToken ct)
    {
        var mail = Normalizar(req.Email);
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Email == mail, ct);
        var ahora = clock.GetUtcNow();

        if (u is null || u.PasswordHash is null)
        {
            hasher.Verify(_dummy ??= hasher.Hash("relleno-Sin-Usuario-1"), req.Password ?? "", out _);
            throw Credenciales();
        }
        if (u.BloqueadoHasta > ahora)
            throw new AuthException("CUENTA_BLOQUEADA", "Demasiados intentos fallidos. Inténtalo más tarde.", 423);

        if (!hasher.Verify(u.PasswordHash, req.Password ?? "", out var rehash))
        {
            u.IntentosFallidos++;
            if (u.IntentosFallidos >= MaxIntentos) { u.BloqueadoHasta = ahora + Bloqueo; u.IntentosFallidos = 0; }
            await db.SaveChangesAsync(ct);
            throw Credenciales();
        }
        if (!u.Activo) throw Credenciales();
        if (!u.EmailVerificado)
        {
            // La contraseña es correcta: se reenvía el enlace, como mucho una vez cada EsperaReenvio.
            if (u.VerificacionExpiraEn is not { } caduca || ahora - (caduca - CaducidadVerificacion) >= EsperaReenvio)
                await EnviarVerificacionAsync(u, ct);
            throw new AuthException("CORREO_NO_VERIFICADO", "Confirma tu correo antes de entrar: revisa tu bandeja de entrada.", 403);
        }

        u.IntentosFallidos = 0;
        u.BloqueadoHasta = null;
        u.UltimoAcceso = ahora;
        if (rehash) u.PasswordHash = hasher.Hash(req.Password!);
        await db.SaveChangesAsync(ct);
        return Emitir(u);
    }

    /// <summary>Alta abierta de jugador o, con <c>NombreTienda</c>, de tienda (crea también su comercio). No inicia sesión: antes hay que verificar el correo.</summary>
    public async Task RegistrarAsync(RegistroRequest req, CancellationToken ct)
    {
        var mail = Normalizar(req.Email);
        if (!EmailRx.IsMatch(mail) || mail.Length > 254) throw new AuthException("EMAIL_INVALIDO", "El correo no es válido.", 400);
        ValidarPassword(req.Password);
        if (await db.Usuarios.AnyAsync(x => x.Email == mail, ct))
            throw new AuthException("EMAIL_EXISTE", "Ya existe una cuenta con ese correo.", 409);

        var ahora = clock.GetUtcNow();
        var nombre = Recortar(req.Nombre, 120);
        var tienda = Recortar(req.NombreTienda, 160);
        var esTienda = req.NombreTienda is not null;
        if (esTienda && tienda is null) throw new AuthException("TIENDA_REQUERIDA", "Falta el nombre de la tienda.", 400);
        var club = Recortar(req.NombreClub, 160);
        var esClub = req.NombreClub is not null;
        if (esClub && (club is null || esTienda)) throw new AuthException("CLUB_REQUERIDO", "Falta el nombre del club.", 400);
        // Un club usa el mismo tipo de cuenta que una tienda: no accede a las funciones de jugador.
        var esComercio = esTienda || esClub;

        var u = new Usuario
        {
            Id = Guid.NewGuid(), Email = mail, Nombre = nombre ?? tienda ?? club, Apellidos = Recortar(req.Apellidos, 80),
            TipoCuenta = esComercio ? CuentaTipo.Tienda : CuentaTipo.Jugador,
            PasswordHash = hasher.Hash(req.Password), CreatedAt = ahora, UpdatedAt = ahora,
        };
        db.Usuarios.Add(u);
        if (esComercio)
            db.Comercios.Add(new Comercio { Id = Guid.NewGuid(), Nombre = (tienda ?? club)!, Tipo = esClub ? ComercioTipo.Club : ComercioTipo.Tienda, OwnerId = u.Id, CreatedAt = ahora, UpdatedAt = ahora });

        await db.SaveChangesAsync(ct); // una sola transacción: o se crea todo o nada
        await EnviarVerificacionAsync(u, ct);
    }

    private static readonly TimeSpan CaducidadVerificacion = TimeSpan.FromHours(24);
    private static readonly TimeSpan EsperaReenvio = TimeSpan.FromMinutes(2);

    private async Task EnviarVerificacionAsync(Usuario u, CancellationToken ct)
    {
        var token = Base64Url(RandomNumberGenerator.GetBytes(32));
        u.VerificacionTokenHash = Sha256(token);
        u.VerificacionExpiraEn = clock.GetUtcNow() + CaducidadVerificacion;
        await db.SaveChangesAsync(ct);
        try
        {
            await verificacion.EnviarAsync(u, token, ct);
        }
        catch (Exception e) when (e is not OperationCanceledException)
        {
            // Sin caducidad guardada, el siguiente intento de entrar reenvía sin esperar.
            u.VerificacionExpiraEn = null;
            await db.SaveChangesAsync(ct);
            throw new AuthException("CORREO_NO_ENVIADO", "La cuenta está creada, pero no se pudo enviar el correo de verificación. Inicia sesión más tarde para reenviarlo.", 503);
        }
    }

    public async Task VerificarCorreoAsync(string? email, string? token, CancellationToken ct)
    {
        var mail = Normalizar(email);
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Email == mail && x.Activo, ct);
        var ok = u?.VerificacionTokenHash is not null
                 && CryptographicOperations.FixedTimeEquals(Encoding.ASCII.GetBytes(u.VerificacionTokenHash), Encoding.ASCII.GetBytes(Sha256(token ?? "")))
                 && (u.EmailVerificado || u.VerificacionExpiraEn > clock.GetUtcNow());
        if (!ok) throw new AuthException("TOKEN_INVALIDO", "El enlace no es válido o ha caducado.", 400);
        u!.EmailVerificado = true;
        await db.SaveChangesAsync(ct);
    }

    public async Task CambiarPasswordAsync(Guid usuarioId, CambiarPasswordRequest req, CancellationToken ct)
    {
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Id == usuarioId && x.Activo, ct)
                ?? throw new AuthException("NO_AUTORIZADO", "Usuario no válido.", 401);
        if (u.PasswordHash is null || !hasher.Verify(u.PasswordHash, req.PasswordActual ?? "", out _))
            throw new AuthException("PASSWORD_ACTUAL_INCORRECTA", "La contraseña actual no es correcta.", 400);
        ValidarPassword(req.PasswordNueva);
        u.PasswordHash = hasher.Hash(req.PasswordNueva);
        await db.SaveChangesAsync(ct);
    }

    public async Task<PerfilResponse> PerfilAsync(Guid usuarioId, CancellationToken ct)
    {
        var u = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(x => x.Id == usuarioId && x.Activo, ct)
                ?? throw new AuthException("NO_AUTORIZADO", "Usuario no válido.", 401);
        return new PerfilResponse(u.Id, u.Email, u.Nombre, u.Apellidos, u.TipoCuenta.ToCodigo());
    }

    private TokenResponse Emitir(Usuario u)
    {
        var t = tokens.Create(u, [u.TipoCuenta.ToCodigo()]);
        return new TokenResponse(t.Value, t.ExpiresAt);
    }

    private static readonly TimeSpan CaducidadReset = TimeSpan.FromHours(1);

    /// <summary>Siempre termina igual exista o no el correo, para no revelar qué cuentas existen.</summary>
    public async Task SolicitarResetAsync(SolicitarResetRequest req, CancellationToken ct)
    {
        var mail = Normalizar(req.Email);
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Email == mail && x.Activo, ct);
        if (u is null) return;
        var token = Base64Url(RandomNumberGenerator.GetBytes(32));
        u.ResetTokenHash = Sha256(token);
        u.ResetExpiraEn = clock.GetUtcNow() + CaducidadReset;
        await db.SaveChangesAsync(ct);
        await notifier.EnviarAsync(u, token, ct);
    }

    public async Task RestablecerPasswordAsync(RestablecerPasswordRequest req, CancellationToken ct)
    {
        var mail = Normalizar(req.Email);
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Email == mail && x.Activo, ct);
        var ok = u?.ResetTokenHash is not null && u.ResetExpiraEn > clock.GetUtcNow()
                 && CryptographicOperations.FixedTimeEquals(Encoding.ASCII.GetBytes(u.ResetTokenHash), Encoding.ASCII.GetBytes(Sha256(req.Token ?? "")));
        if (!ok) throw new AuthException("TOKEN_INVALIDO", "El enlace no es válido o ha caducado.", 400);
        ValidarPassword(req.PasswordNueva);
        u!.PasswordHash = hasher.Hash(req.PasswordNueva);
        u.ResetTokenHash = null;
        u.ResetExpiraEn = null;
        u.EmailVerificado = true; // el enlace llegó a su buzón
        u.IntentosFallidos = 0;
        u.BloqueadoHasta = null;
        await db.SaveChangesAsync(ct);
    }

    private static string Sha256(string s) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(s)));
    private static string Base64Url(byte[] b) => Convert.ToBase64String(b).TrimEnd('=').Replace('+', '-').Replace('/', '_');

    private static string Normalizar(string? email) => (email ?? "").Trim().ToLowerInvariant();
    private static string? Recortar(string? s, int max) { s = s?.Trim(); return string.IsNullOrEmpty(s) ? null : s.Length > max ? s[..max] : s; }
    private static AuthException Credenciales() => new("CREDENCIALES_INVALIDAS", "Correo o contraseña incorrectos.", 401);

    private static void ValidarPassword(string? p)
    {
        if (p is null || p.Length < 8 || p.Length > 128 || !p.Any(char.IsLetter) || !p.Any(char.IsDigit))
            throw new AuthException("PASSWORD_DEBIL", "La contraseña debe tener entre 8 y 128 caracteres, con letras y números.", 400);
    }
}
