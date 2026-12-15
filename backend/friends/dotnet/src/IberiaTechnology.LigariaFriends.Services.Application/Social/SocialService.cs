using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Grupos;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Social;

/// <summary>Búsqueda de jugadores, amigos, WhatsApp y mensajes internos: reemplaza a <c>buscar_jugadores</c>, <c>anadir_amigo</c>, <c>whatsapp_de</c>, <c>enviar_mensaje</c>, <c>marcar_leidos</c> y <c>mis_conversaciones</c>.</summary>
public sealed class SocialService(IAppDbContext db, TimeProvider clock)
{
    private readonly Notificador avisos = new(db, clock);

    private IQueryable<Guid> CompanerosDeGrupo(Guid uid)
    {
        var mios = db.GruposMiembros.Where(m => m.UsuarioId == uid).Select(m => m.GrupoId);
        return db.GruposMiembros.Where(m => mios.Contains(m.GrupoId) && m.UsuarioId != uid).Select(m => m.UsuarioId);
    }

    private async Task<bool> EsAmigoAsync(Guid uid, Guid otro, CancellationToken ct) =>
        await db.Contactos.AnyAsync(c => c.UsuarioId == uid && c.ContactoId == otro, ct) || await CompanerosDeGrupo(uid).AnyAsync(x => x == otro, ct);

    /// <summary>Se puede tratar con alguien con quien compartes grupo, que es tu amigo (o te añadió) o que es «buscable».</summary>
    public async Task<bool> PuedeTratarAsync(Guid uid, Guid otro, CancellationToken ct)
    {
        if (await db.Usuarios.AnyAsync(u => (u.Id == uid || u.Id == otro) && u.TipoCuenta == Domain.Enums.CuentaTipo.Tienda, ct)) return false;
        if (otro == Guid.Empty || otro == uid) return false;
        if (await db.Contactos.AnyAsync(c => (c.UsuarioId == uid && c.ContactoId == otro) || (c.UsuarioId == otro && c.ContactoId == uid), ct)) return true;
        if (await CompanerosDeGrupo(uid).AnyAsync(x => x == otro, ct)) return true;
        return await db.Usuarios.AnyAsync(u => u.Id == otro && u.Buscable && u.Activo, ct);
    }

    public async Task<List<JugadorBuscadoDto>> BuscarAsync(Guid uid, string? texto, string? provincia, string? localidad, int limite, CancellationToken ct)
    {
        if (await db.EsTiendaAsync(uid, ct)) return [];
        var t = (texto ?? "").Trim().ToLower(); var p = (provincia ?? "").Trim().ToLower(); var l = (localidad ?? "").Trim().ToLower();
        var q = db.Usuarios.AsNoTracking().Where(u => u.Id != uid && u.Buscable && u.Activo && u.TipoCuenta == Domain.Enums.CuentaTipo.Jugador);
        if (t.Length > 0) q = q.Where(u => ((u.Apodo ?? "") + " " + (u.Nombre ?? "") + " " + (u.Apellidos ?? "")).ToLower().Contains(t));
        if (p.Length > 0) q = q.Where(u => (u.Provincia ?? "").Trim().ToLower() == p);
        if (l.Length > 0) q = q.Where(u => (u.Localidad ?? "").ToLower().Contains(l));
        var amigos = (await db.Contactos.Where(c => c.UsuarioId == uid).Select(c => c.ContactoId).ToListAsync(ct)).Concat(await CompanerosDeGrupo(uid).ToListAsync(ct)).ToHashSet();
        var f = await q.ToListAsync(ct);
        return f.Select(u => new JugadorBuscadoDto(u.Id, GruposService.NombreDe(u), u.Provincia, u.Localidad, amigos.Contains(u.Id),
                u.TelefonoVisible && !string.IsNullOrWhiteSpace(u.Telefono)))
            .OrderByDescending(j => j.EsAmigo).ThenBy(j => j.Nombre, StringComparer.CurrentCultureIgnoreCase)
            .Take(Math.Clamp(limite <= 0 ? 50 : limite, 1, 100)).ToList();
    }

    public async Task AnadirAmigoAsync(Guid uid, Guid otro, CancellationToken ct)
    {
        if (!await PuedeTratarAsync(uid, otro, ct)) throw NegocioException.Prohibido("No puedes añadir a esa persona.");
        if (!await db.Contactos.AnyAsync(c => c.UsuarioId == uid && c.ContactoId == otro, ct))
        {
            db.Contactos.Add(new Contacto { UsuarioId = uid, ContactoId = otro, CreatedAt = clock.GetUtcNow() });
            await db.SaveChangesAsync(ct);
        }
    }

    /// <summary>Teléfono para WhatsApp, o null si la persona no lo comparte o no puedes tratar con ella.</summary>
    public async Task<string?> WhatsappAsync(Guid uid, Guid otro, CancellationToken ct)
    {
        var u = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(x => x.Id == otro, ct);
        if (u is null || !u.TelefonoVisible || string.IsNullOrWhiteSpace(u.Telefono)) return null;
        return await PuedeTratarAsync(uid, otro, ct) ? u.Telefono!.Trim() : null;
    }

    // ───────── Mensajes ─────────
    public async Task<List<MensajeDto>> MensajesAsync(Guid uid, Guid con, CancellationToken ct)
    {
        var f = await db.Mensajes.AsNoTracking().Where(m => (m.De == uid && m.Para == con) || (m.De == con && m.Para == uid)).OrderBy(m => m.CreatedAt).ToListAsync(ct);
        return f.Select(m => new MensajeDto(m.Id, m.De == uid, m.Texto, m.CreatedAt)).ToList();
    }

    public async Task EnviarAsync(Guid uid, Guid para, string? texto, CancellationToken ct)
    {
        await db.ExigirJugadoresAsync(ct, uid, para);
        var t = (texto ?? "").Trim();
        if (t.Length is 0 or > 1000) throw NegocioException.Invalido("El mensaje debe tener entre 1 y 1000 caracteres.");
        if (!await PuedeTratarAsync(uid, para, ct)) throw NegocioException.Prohibido("No puedes escribir a esa persona.");
        db.Mensajes.Add(new Mensaje { Id = Guid.NewGuid(), De = uid, Para = para, Texto = t, CreatedAt = clock.GetUtcNow() });
        await avisos.AvisarAsync(para, Notificador.Tipos.Mensaje, await avisos.NombreAsync(uid, ct), t.Length > 140 ? t[..140] : t, new Dictionary<string, object?> { ["de"] = uid }, uid, ct);
        await db.SaveChangesAsync(ct);
    }

    public async Task MarcarLeidosAsync(Guid uid, Guid con, CancellationToken ct)
    {
        var ahora = clock.GetUtcNow();
        foreach (var m in await db.Mensajes.Where(x => x.Para == uid && x.De == con && x.LeidoAt == null).ToListAsync(ct)) m.LeidoAt = ahora;
        await db.SaveChangesAsync(ct);
    }

    public async Task<List<ConversacionDto>> ConversacionesAsync(Guid uid, CancellationToken ct)
    {
        var f = await db.Mensajes.AsNoTracking().Where(m => m.De == uid || m.Para == uid)
            .Select(m => new { Con = m.De == uid ? m.Para : m.De, m.Texto, m.CreatedAt, Nuevo = m.Para == uid && m.LeidoAt == null }).ToListAsync(ct);
        var ids = f.Select(x => x.Con).Distinct().ToList();
        var nombres = (await db.Usuarios.AsNoTracking().Where(u => ids.Contains(u.Id)).ToListAsync(ct)).ToDictionary(u => u.Id, GruposService.NombreDe);
        return f.GroupBy(x => x.Con).Where(g => nombres.ContainsKey(g.Key)).Select(g =>
            {
                var ult = g.OrderByDescending(x => x.CreatedAt).First();
                return new ConversacionDto(g.Key, nombres[g.Key], ult.Texto, ult.CreatedAt, g.Count(x => x.Nuevo));
            }).OrderByDescending(c => c.Fecha).ToList();
    }
}
