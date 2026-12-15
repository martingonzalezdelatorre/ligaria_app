using System.Security.Cryptography;
using System.Text.RegularExpressions;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Grupos;

/// <summary>Grupos de amigos: reemplaza a <c>crear_grupo</c>, <c>unirse_a_grupo</c>, <c>regenerar_codigo</c>, <c>salir_de_grupo</c> y las políticas de <c>grupo_miembro</c>.</summary>
public sealed partial class GruposService(IAppDbContext db, IInvitacionGrupoNotifier invitaciones, TimeProvider clock)
{
    [GeneratedRegex(@"^[^@\s]+@[^@\s]+\.[^@\s]+$")] private static partial Regex EmailRx();

    public static string NombreDe(Usuario u) =>
        !string.IsNullOrWhiteSpace(u.Apodo) ? u.Apodo!.Trim()
        : !string.IsNullOrWhiteSpace(((u.Nombre ?? "") + " " + (u.Apellidos ?? "")).Trim()) ? ((u.Nombre ?? "") + " " + (u.Apellidos ?? "")).Trim()
        : "Jugador";

    private static string GenerarCodigo() => Convert.ToHexString(RandomNumberGenerator.GetBytes(5)); // 10 caracteres

    private async Task<string> CodigoLibreAsync(CancellationToken ct)
    {
        for (var i = 0; i < 10; i++)
        {
            var c = GenerarCodigo();
            if (!await db.Grupos.AnyAsync(g => g.CodigoInvitacion == c, ct)) return c;
        }
        throw NegocioException.Conflicto("CODIGO_NO_GENERADO", "No se pudo generar un código de invitación.");
    }

    private Task<bool> EsMiembroAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid, ct);
    private Task<bool> EsAdminAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid && m.Rol == RolGrupo.Admin, ct);

    private async Task<Grupo> GrupoAsync(Guid id, CancellationToken ct) =>
        await db.Grupos.FirstOrDefaultAsync(g => g.Id == id, ct) ?? throw NegocioException.NoEncontrado("Grupo no encontrado.");

    // ───────── Grupos ─────────
    public async Task<List<GrupoDto>> MisGruposAsync(Guid uid, CancellationToken ct)
    {
        var f = await db.GruposMiembros.AsNoTracking().Where(m => m.UsuarioId == uid).OrderBy(m => m.Grupo.Nombre)
            .Select(m => new { m.Grupo.Id, m.Grupo.Nombre, m.Grupo.Descripcion, m.Grupo.CodigoInvitacion, m.Rol, N = m.Grupo.Miembros.Count }).ToListAsync(ct);
        return f.Select(x => new GrupoDto(x.Id, x.Nombre, x.Descripcion, x.CodigoInvitacion, x.Rol.ToCodigo(), x.N)).ToList();
    }

    public async Task<Guid> CrearAsync(Guid uid, CrearGrupoRequest r, CancellationToken ct)
    {
        await db.ExigirJugadoresAsync(ct, uid);
        var nombre = (r.Nombre ?? "").Trim();
        if (nombre.Length is < 2 or > 60) throw NegocioException.Invalido("El nombre del grupo debe tener entre 2 y 60 caracteres.");
        var desc = string.IsNullOrWhiteSpace(r.Descripcion) ? null : r.Descripcion.Trim();
        if (desc is { Length: > 500 }) throw NegocioException.Invalido("La descripción es demasiado larga.");
        var g = new Grupo { Id = Guid.NewGuid(), Nombre = nombre, Descripcion = desc, CodigoInvitacion = await CodigoLibreAsync(ct), CreadoPor = uid, CreatedAt = clock.GetUtcNow() };
        db.Grupos.Add(g);
        db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = uid, Rol = RolGrupo.Admin, CreatedAt = g.CreatedAt });
        await db.SaveChangesAsync(ct);
        return g.Id;
    }

    /// <summary>Se une con el código. Si lo trae un invitador que sigue en el grupo (o el creador), este añade al nuevo miembro como amigo.</summary>
    public async Task<Guid> UnirseAsync(Guid uid, UnirseRequest r, CancellationToken ct)
    {
        await db.ExigirJugadoresAsync(ct, uid);
        var codigo = (r.Codigo ?? "").Trim().ToUpperInvariant();
        var g = await db.Grupos.FirstOrDefaultAsync(x => x.CodigoInvitacion == codigo, ct) ?? throw NegocioException.NoEncontrado("Código de invitación no válido.");
        var nuevo = !await EsMiembroAsync(uid, g.Id, ct);
        if (nuevo) db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = uid, Rol = RolGrupo.Miembro, CreatedAt = clock.GetUtcNow() });
        var inv = g.CreadoPor;
        if (r.Invitador is { } p && await EsMiembroAsync(p, g.Id, ct)) inv = p;
        if (nuevo && inv is { } i && i != uid && !await db.Contactos.AnyAsync(c => c.UsuarioId == i && c.ContactoId == uid, ct))
            db.Contactos.Add(new Contacto { UsuarioId = i, ContactoId = uid, CreatedAt = clock.GetUtcNow() });
        await db.SaveChangesAsync(ct);
        return g.Id;
    }

    public async Task<string> RegenerarCodigoAsync(Guid uid, Guid grupo, CancellationToken ct)
    {
        var g = await GrupoAsync(grupo, ct);
        if (!await EsAdminAsync(uid, grupo, ct)) throw NegocioException.Prohibido("Solo un administrador puede regenerar el código.");
        g.CodigoInvitacion = await CodigoLibreAsync(ct);
        await db.SaveChangesAsync(ct);
        return g.CodigoInvitacion;
    }

    /// <summary>Un grupo siempre conserva al menos un administrador.</summary>
    private async Task ExigirOtroAdminAsync(Guid grupo, Guid salvo, CancellationToken ct)
    {
        if (!await db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.Rol == RolGrupo.Admin && m.UsuarioId != salvo, ct))
            throw NegocioException.Conflicto("ULTIMO_ADMIN", "El grupo debe conservar al menos un administrador.");
    }

    public async Task SalirAsync(Guid uid, Guid grupo, CancellationToken ct)
    {
        var m = await db.GruposMiembros.FirstOrDefaultAsync(x => x.GrupoId == grupo && x.UsuarioId == uid, ct);
        if (m is null) return;
        if (m.Rol == RolGrupo.Admin) await ExigirOtroAdminAsync(grupo, uid, ct);
        db.GruposMiembros.Remove(m);
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Solo el creador del grupo (que además sea administrador) puede eliminarlo.</summary>
    public async Task EliminarAsync(Guid uid, Guid grupo, CancellationToken ct)
    {
        var g = await GrupoAsync(grupo, ct);
        if (g.CreadoPor != uid || !await EsAdminAsync(uid, grupo, ct)) throw NegocioException.Prohibido("Solo el creador del grupo puede eliminarlo.");
        // Lo que no cascadea en SQL Server (partidos de liga y su confirmación, marcadores) se borra aquí.
        await Amistosos.ResultadosCompartidos.BorrarPartidosAsync(db, await db.Partidos.Where(p => p.Liga.GrupoId == grupo).Select(p => p.Id).ToListAsync(ct), ct);
        foreach (var a in await db.Amistosos.Where(a => a.GrupoId == grupo).Select(a => a.Id).ToListAsync(ct)) await Amistosos.ResultadosCompartidos.BorrarAmistosoAsync(db, a, ct);
        db.Marcadores.RemoveRange(await db.Marcadores.Where(m => m.GrupoId == grupo).ToListAsync(ct));
        db.GruposMiembros.RemoveRange(await db.GruposMiembros.Where(m => m.GrupoId == grupo).ToListAsync(ct));
        db.Grupos.Remove(g);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Miembros ─────────
    public async Task<List<MiembroDto>> MiembrosAsync(Guid uid, Guid grupo, CancellationToken ct)
    {
        var g = await GrupoAsync(grupo, ct);
        if (!await EsMiembroAsync(uid, grupo, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var f = await db.GruposMiembros.AsNoTracking().Where(m => m.GrupoId == grupo).Select(m => new { m.UsuarioId, m.Rol, m.Alias, m.Usuario }).ToListAsync(ct);
        return f.Select(x => new MiembroDto(x.UsuarioId, !string.IsNullOrWhiteSpace(x.Alias) ? x.Alias!.Trim() : NombreDe(x.Usuario), x.Rol == RolGrupo.Admin, x.UsuarioId == uid, x.UsuarioId == g.CreadoPor))
            .OrderByDescending(m => m.EsAdmin).ThenBy(m => m.Nombre, StringComparer.CurrentCultureIgnoreCase).ToList();
    }

    public async Task CambiarAdminAsync(Guid uid, Guid grupo, Guid usuario, bool admin, CancellationToken ct)
    {
        var g = await GrupoAsync(grupo, ct);
        if (!await EsAdminAsync(uid, grupo, ct)) throw NegocioException.Prohibido("Solo un administrador puede cambiar los roles.");
        var m = await db.GruposMiembros.FirstOrDefaultAsync(x => x.GrupoId == grupo && x.UsuarioId == usuario, ct) ?? throw NegocioException.NoEncontrado("Esa persona no es miembro del grupo.");
        var rol = admin ? RolGrupo.Admin : RolGrupo.Miembro;
        if (m.Rol == rol) return;
        if (!admin)
        {
            if (usuario == g.CreadoPor) throw NegocioException.Conflicto("CREADOR_INTOCABLE", "El creador del grupo siempre es administrador.");
            await ExigirOtroAdminAsync(grupo, usuario, ct);
        }
        m.Rol = rol;
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Un administrador expulsa a un miembro (nunca al creador).</summary>
    public async Task ExpulsarAsync(Guid uid, Guid grupo, Guid usuario, CancellationToken ct)
    {
        var g = await GrupoAsync(grupo, ct);
        if (!await EsAdminAsync(uid, grupo, ct)) throw NegocioException.Prohibido("Solo un administrador puede expulsar.");
        if (usuario == g.CreadoPor && usuario != uid) throw NegocioException.Conflicto("CREADOR_INTOCABLE", "El creador del grupo no puede ser expulsado.");
        var m = await db.GruposMiembros.FirstOrDefaultAsync(x => x.GrupoId == grupo && x.UsuarioId == usuario, ct);
        if (m is null) return;
        if (m.Rol == RolGrupo.Admin) await ExigirOtroAdminAsync(grupo, usuario, ct);
        db.GruposMiembros.Remove(m);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Amigos ─────────
    public async Task<List<ContactoDto>> ContactosAsync(Guid uid, CancellationToken ct)
    {
        var f = await db.Contactos.AsNoTracking().Where(c => c.UsuarioId == uid).Select(c => c.ContactoUsuario).ToListAsync(ct);
        return f.Select(u => new ContactoDto(u.Id, NombreDe(u))).OrderBy(c => c.Nombre, StringComparer.CurrentCultureIgnoreCase).ToList();
    }

    /// <summary>Quienes pueden jugar un amistoso contigo: tú, tus amigos y los miembros de tus grupos.</summary>
    public async Task<List<JugadorPosibleDto>> JugadoresPosiblesAsync(Guid uid, CancellationToken ct)
    {
        var mios = db.GruposMiembros.Where(m => m.UsuarioId == uid).Select(m => m.GrupoId);
        var deGrupos = await db.GruposMiembros.AsNoTracking().Where(m => mios.Contains(m.GrupoId)).Select(m => m.Usuario).ToListAsync(ct);
        var amigos = await db.Contactos.AsNoTracking().Where(c => c.UsuarioId == uid).Select(c => c.ContactoUsuario).ToListAsync(ct);
        var yo = await db.Usuarios.AsNoTracking().FirstAsync(u => u.Id == uid, ct);
        return deGrupos.Concat(amigos).Append(yo).GroupBy(u => u.Id).Select(g => g.First())
            .Select(u => new JugadorPosibleDto(u.Id, NombreDe(u), u.Id == uid))
            .OrderByDescending(j => j.EsYo).ThenBy(j => j.Nombre, StringComparer.CurrentCultureIgnoreCase).ToList();
    }

    public async Task AnadirContactoAGrupoAsync(Guid uid, Guid grupo, Guid usuario, CancellationToken ct)
    {
        await db.ExigirJugadoresAsync(ct, usuario);
        await GrupoAsync(grupo, ct);
        if (!await EsAdminAsync(uid, grupo, ct)) throw NegocioException.Prohibido("Solo un administrador puede añadir amigos al grupo.");
        if (!await db.Contactos.AnyAsync(c => c.UsuarioId == uid && c.ContactoId == usuario, ct)) throw NegocioException.Prohibido("Esa persona no está entre tus amigos.");
        if (!await EsMiembroAsync(usuario, grupo, ct))
        {
            db.GruposMiembros.Add(new GrupoMiembro { GrupoId = grupo, UsuarioId = usuario, Rol = RolGrupo.Miembro, CreatedAt = clock.GetUtcNow() });
            await db.SaveChangesAsync(ct);
        }
    }

    /// <summary>Envía por correo el enlace de invitación (con el código del grupo y quién invita). Cualquier miembro puede invitar.</summary>
    public async Task InvitarPorEmailAsync(Guid uid, Guid grupo, InvitarEmailRequest r, CancellationToken ct)
    {
        var mail = (r.Email ?? "").Trim().ToLowerInvariant();
        if (!EmailRx().IsMatch(mail) || mail.Length > 254) throw NegocioException.Invalido("Email no válido.");
        if (!Uri.TryCreate((r.UrlApp ?? "").Trim(), UriKind.Absolute, out var url) || url.Scheme is not ("http" or "https"))
            throw NegocioException.Invalido("La dirección de la app no es válida.");
        var g = await GrupoAsync(grupo, ct);
        if (!await EsMiembroAsync(uid, grupo, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var yo = await db.Usuarios.AsNoTracking().FirstAsync(u => u.Id == uid, ct);
        var enlace = $"{url.GetLeftPart(UriPartial.Authority)}{url.AbsolutePath.TrimEnd('/')}/?codigo={g.CodigoInvitacion}&por={uid}";
        try { await invitaciones.EnviarAsync(mail, g.Nombre, NombreDe(yo), enlace, ct); }
        catch (Exception) when (!ct.IsCancellationRequested) { throw new NegocioException("INVITACION_NO_ENVIADA", "No se pudo enviar la invitación.", 502); }
    }
}
