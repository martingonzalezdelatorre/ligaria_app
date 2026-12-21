using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Auth;

/// <summary>Autenticación contra la tabla usuario de la propia base de datos.</summary>
public sealed class AuthService(IAppDbContext db, IPasswordHasher hasher, ITokenService tokens, IPasswordResetNotifier notifier, IInvitacionTokens invitacionTokens, TimeProvider clock, IBienvenidaNotifier? bienvenida = null)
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

        u.IntentosFallidos = 0;
        u.BloqueadoHasta = null;
        u.UltimoAcceso = ahora;
        if (rehash) u.PasswordHash = hasher.Hash(req.Password!);
        await db.SaveChangesAsync(ct);
        return await EmitirAsync(u, ct);
    }

    public async Task<TokenResponse> RegistrarAsync(RegistroRequest req, CancellationToken ct)
    {
        var mail = Normalizar(req.Email);
        if (!EmailRx.IsMatch(mail) || mail.Length > 254) throw new AuthException("EMAIL_INVALIDO", "El correo no es válido.", 400);
        ValidarPassword(req.Password);
        var perfil = string.IsNullOrWhiteSpace(req.Perfil) ? null : req.Perfil.Trim().ToLowerInvariant();
        if (perfil is not null && perfil is not ("escuela" or "ayuntamiento" or "organizador"))
            throw new AuthException("PERFIL_INVALIDO", "Solo escuelas, ayuntamientos y organizadores se registran en la web; el resto, por invitación.", 400);
        if (await db.Usuarios.AnyAsync(x => x.Email == mail, ct))
            throw new AuthException("EMAIL_EXISTE", "Ya existe una cuenta con ese correo.", 409);

        var ahora = clock.GetUtcNow();
        // Las invitaciones pendientes solo se aplican si el alta trae el token del correo de invitación: demuestra que
        // quien se registra es dueño de ese buzón (si no, bastaría conocer un correo invitado para quedarse con su rol).
        var invitaciones = invitacionTokens.Valido(mail, req.InvitacionToken)
            ? await db.Invitaciones.Where(i => i.Email == mail && i.AplicadaEn == null && i.CaducaEn > ahora).ToListAsync(ct)
            : [];
        if (perfil is null && invitaciones.Count == 0)
            throw new AuthException("REGISTRO_SOLO_INVITACION", "Para registrarte por invitación usa el enlace del correo que recibiste; puede haber caducado.", 403);

        var nombre = Recortar(req.Nombre, 120);
        var u = new Usuario
        {
            Id = Guid.NewGuid(), Email = mail, Nombre = nombre, Apellidos = Recortar(req.Apellidos, 120),
            PasswordHash = hasher.Hash(req.Password), CreatedAt = ahora, UpdatedAt = ahora, UltimoAcceso = ahora,
            TerminosVersion = Recortar(req.TerminosVersion, 20), TerminosAceptadosEn = Recortar(req.TerminosVersion, 20) is null ? null : ahora,
        };
        db.Usuarios.Add(u);

        var roles = await db.Roles.ToDictionaryAsync(r => r.Codigo, r => r.Id, ct);
        foreach (var inv in invitaciones)
        {
            db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u.Id, RolId = inv.RolId, OrganizacionId = inv.OrganizacionId, CompeticionId = inv.CompeticionId, CreatedAt = ahora });
            if (inv.JugadorId is { } jid)
            {
                if (inv.RolId == roles["TUTOR"])
                    { db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = u.Id, JugadorId = jid, Parentesco = inv.Parentesco }); if (u.Telefono is null && inv.TelefonoContacto is not null) u.Telefono = inv.TelefonoContacto; }
                else if (inv.RolId == roles["JUGADOR"])
                {
                    var j = await db.Jugadores.FirstOrDefaultAsync(x => x.Id == jid && x.UsuarioId == null, ct);
                    if (j is not null) j.UsuarioId = u.Id;
                }
            }
            inv.AplicadaEn = ahora;
        }

        string? entidadCreada = null;
        if (perfil is not null)
        {
            var tipo = perfil switch { "escuela" => OrganizacionTipo.Escuela, "ayuntamiento" => OrganizacionTipo.Ayuntamiento, _ => OrganizacionTipo.GrupoAmigos };
            var ent = Recortar(req.Entidad, 160);
            if (ent is null && perfil == "organizador") ent = $"Ligas de {nombre ?? mail.Split('@')[0]}";
            if (ent is null) throw new AuthException("ESCUELA_REQUERIDA", "Falta el nombre de la entidad.", 400);
            if (await db.Organizaciones.AnyAsync(o => o.Tipo == tipo && o.Nombre == ent, ct))
                throw new AuthException("ESCUELA_EXISTE", "La entidad ya existe.", 409);
            // Toda organización nueva empieza con la prueba gratuita (sin tarjeta); al acabar pasa a solo lectura hasta que contrate.
            var org = new Organizacion
            {
                Id = Guid.NewGuid(), Tipo = tipo, Nombre = ent, CreatedAt = ahora,
                Plan = PlanTipo.Prueba, PruebaHasta = ahora.AddDays(Suscripciones.Planes.DiasPrueba),
            };
            db.Organizaciones.Add(org);
            entidadCreada = ent;
            var cod = perfil == "escuela" ? "ADMIN_ESCUELAS" : "ORGANIZADOR_LIGAS";
            db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u.Id, RolId = roles[cod], OrganizacionId = org.Id, CreatedAt = ahora });
        }

        await db.SaveChangesAsync(ct); // una sola transacción: o se crea todo o nada
        if (entidadCreada is not null && bienvenida is not null) await bienvenida.EnviarAsync(mail, nombre, entidadCreada, ct);
        return await EmitirAsync(u, ct);
    }

    /// <summary>Crea (o actualiza la contraseña de) un superadministrador de la plataforma: rol ADMINISTRADOR sin organización.</summary>
    public async Task<bool> CrearAdministradorAsync(string email, string password, string? nombre, CancellationToken ct)
    {
        var mail = Normalizar(email);
        if (!EmailRx.IsMatch(mail)) throw new AuthException("EMAIL_INVALIDO", "El correo no es válido.", 400);
        ValidarPassword(password);
        var ahora = clock.GetUtcNow();
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Email == mail, ct);
        var nuevo = u is null;
        if (u is null) { u = new Usuario { Id = Guid.NewGuid(), Email = mail, CreatedAt = ahora }; db.Usuarios.Add(u); }
        u.Nombre ??= Recortar(nombre, 120);
        u.Activo = true; u.UpdatedAt = ahora; u.IntentosFallidos = 0; u.BloqueadoHasta = null;
        u.PasswordHash = hasher.Hash(password);
        var rolId = await db.Roles.Where(r => r.Codigo == "ADMINISTRADOR").Select(r => r.Id).SingleAsync(ct);
        if (!await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == u.Id && a.RolId == rolId && a.OrganizacionId == null && a.CompeticionId == null, ct))
            db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u.Id, RolId = rolId, CreatedAt = ahora });
        await db.SaveChangesAsync(ct);
        return nuevo;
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
        var filas = await db.AsignacionesRol.AsNoTracking().Where(a => a.UsuarioId == usuarioId)
            .Select(a => new { a.OrganizacionId, Org = a.Organizacion != null ? a.Organizacion.Nombre : null, Tipo = a.Organizacion != null ? (OrganizacionTipo?)a.Organizacion.Tipo : null, Rol = a.Rol.Codigo })
            .ToListAsync(ct);
        var pert = filas.Select(f => new PertenenciaDto(f.OrganizacionId, f.Org, f.Tipo?.ToCodigo(), f.Rol)).ToList();
        // Organizaciones cuyas ligas co-organizo sin pertenecer a su equipo de gestión.
        var gestionadas = filas.Where(f => f.OrganizacionId != null).Select(f => f.OrganizacionId!.Value).ToHashSet();
        var coorg = await db.AsignacionesRol.AsNoTracking()
            .Where(a => a.UsuarioId == usuarioId && a.Rol.Codigo == "ORGANIZADOR_LIGAS" && a.OrganizacionId == null && a.CompeticionId != null)
            .Select(a => new { Id = a.Competicion!.OrganizacionId, a.Competicion.Organizacion.Nombre, a.Competicion.Organizacion.Tipo })
            .Distinct().ToListAsync(ct);
        pert.AddRange(coorg.Where(c => !gestionadas.Contains(c.Id))
            .Select(c => new PertenenciaDto(c.Id, c.Nombre, c.Tipo.ToCodigo(), "ORGANIZADOR_LIGAS", true)));
        return new PerfilResponse(u.Id, u.Email, u.Nombre, u.Apellidos, pert);
    }

    private async Task<TokenResponse> EmitirAsync(Usuario u, CancellationToken ct)
    {
        var roles = await db.AsignacionesRol.AsNoTracking().Where(a => a.UsuarioId == u.Id).Select(a => a.Rol.Codigo).Distinct().ToListAsync(ct);
        var t = tokens.Create(u, roles);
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
