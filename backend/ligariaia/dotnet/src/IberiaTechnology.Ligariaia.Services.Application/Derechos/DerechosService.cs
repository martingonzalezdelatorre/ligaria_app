using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Derechos;

/// <summary>Derechos sobre los datos personales (RGPD): consentimiento del tutor, acceso y portabilidad, y supresión.</summary>
/// <remarks>Las preferencias de notificaciones forman parte de la exportación cuando se porte el módulo de notificaciones.</remarks>
public sealed class DerechosService(IAppDbContext db, Acceso acceso, TimeProvider clock)
{
    private DateOnly Hoy => DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);
    private bool Mayor(DateOnly? nac) => nac is { } n && n <= Hoy.AddYears(-18);
    private bool MenorDe14(DateOnly? nac) => nac is { } n && n > Hoy.AddYears(-14);

    private Task<bool> EsTutorDeAsync(Guid uid, Guid jugador, CancellationToken ct) =>
        db.TutoresJugador.AnyAsync(t => t.JugadorId == jugador && t.TutorUsuarioId == uid, ct);

    private async Task<bool> EsYoAsync(Guid uid, Guid jugador, CancellationToken ct) =>
        await db.Jugadores.AnyAsync(j => j.Id == jugador && j.UsuarioId == uid, ct);

    // ───────── Consentimiento del tutor ─────────
    /// <summary>Estado del consentimiento de los menores que veo: mis hijos y, si administro una escuela, los suyos.</summary>
    public async Task<List<ConsentimientoDto>> ConsentimientosAsync(Guid uid, Guid? org, CancellationToken ct)
    {
        var admin = await acceso.EsAdminAsync(uid, ct);
        var orgs = await db.AsignacionesRol.Where(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMIN_ESCUELAS" && a.OrganizacionId != null).Select(a => a.OrganizacionId!.Value).ToListAsync(ct);
        var limite = Hoy.AddYears(-18);
        var f = await db.Jugadores.AsNoTracking()
            .Where(j => j.FechaNacimiento != null && j.FechaNacimiento > limite && (org == null || j.OrganizacionId == org))
            .Where(j => db.TutoresJugador.Any(t => t.JugadorId == j.Id && t.TutorUsuarioId == uid)
                        || (j.OrganizacionId != null && (admin || orgs.Contains(j.OrganizacionId.Value))))
            .Select(j => new { j.Id, j.OrganizacionId, j.Nombre, j.Apellidos, Nac = j.FechaNacimiento!.Value })
            .ToListAsync(ct);
        var ids = f.Select(x => x.Id).ToList();
        var cons = await db.Consentimientos.AsNoTracking().Where(c => ids.Contains(c.JugadorId)).ToDictionaryAsync(c => c.JugadorId, ct);
        // Responsable del tratamiento (la escuela), para mostrarlo en el texto del consentimiento.
        var orgIds = f.Where(x => x.OrganizacionId != null).Select(x => x.OrganizacionId!.Value).Distinct().ToList();
        var mios = (await db.TutoresJugador.AsNoTracking().Where(t => t.TutorUsuarioId == uid && ids.Contains(t.JugadorId)).Select(t => t.JugadorId).ToListAsync(ct)).ToHashSet();
        var escuelas = await db.Organizaciones.AsNoTracking().Where(o => orgIds.Contains(o.Id)).ToDictionaryAsync(o => o.Id, ct);
        return f.Select(x =>
        {
            cons.TryGetValue(x.Id, out var c);
            var estado = c is null ? "pendiente" : c.RetiradoEn is not null ? "retirado" : "otorgado";
            Organizacion? esc = null;
            if (x.OrganizacionId is { } oid) escuelas.TryGetValue(oid, out esc);
            var direccion = esc is null ? null : string.Join(", ", new[] { esc.Direccion, esc.CodigoPostal, esc.Ciudad, esc.Provincia }.Where(t => !string.IsNullOrWhiteSpace(t)));
            return new ConsentimientoDto(x.Id, x.OrganizacionId, x.Nombre, x.Apellidos, x.Nac, MenorDe14(x.Nac), estado, c?.OtorgadoEn, c?.RetiradoEn,
                c?.VersionTexto, esc?.Nombre, esc?.Cif, string.IsNullOrEmpty(direccion) ? null : direccion, esc?.EmailContacto, mios.Contains(x.Id));
        }).ToList();
    }

    public async Task DarConsentimientoAsync(Guid uid, Guid jugador, CancellationToken ct)
    {
        if (!await EsTutorDeAsync(uid, jugador, ct)) throw NegocioException.Prohibido("Solo la madre, padre o tutor del jugador puede dar el consentimiento.");
        var j = await db.Jugadores.FirstAsync(x => x.Id == jugador, ct);
        if (Mayor(j.FechaNacimiento)) throw NegocioException.Invalido("El jugador es mayor de edad.");
        var c = await db.Consentimientos.FirstOrDefaultAsync(x => x.JugadorId == jugador, ct);
        if (c is null) db.Consentimientos.Add(c = new ConsentimientoTutor { JugadorId = jugador });
        c.TutorUsuarioId = uid; c.OtorgadoEn = clock.GetUtcNow(); c.RetiradoEn = null; c.VersionTexto = ConsentimientoTexto.Version;
        await db.SaveChangesAsync(ct);
    }

    public async Task RetirarConsentimientoAsync(Guid uid, Guid jugador, CancellationToken ct)
    {
        if (!await EsTutorDeAsync(uid, jugador, ct)) throw NegocioException.Prohibido("Solo la madre, padre o tutor del jugador puede retirar el consentimiento.");
        var c = await db.Consentimientos.FirstOrDefaultAsync(x => x.JugadorId == jugador && x.RetiradoEn == null, ct);
        if (c is null) return;
        c.RetiradoEn = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    // ───────── Acceso y portabilidad ─────────
    private async Task<Dictionary<string, object?>> DatosJugadorAsync(Guid id, CancellationToken ct)
    {
        var j = await db.Jugadores.AsNoTracking().Include(x => x.Organizacion).FirstAsync(x => x.Id == id, ct);
        var equipos = await db.EquiposMiembros.AsNoTracking().Where(m => m.JugadorId == id)
            .Select(m => new { m.Equipo.Nombre, m.Equipo.Deporte, m.FechaAlta, m.Capitan }).ToListAsync(ct);
        var convs = await db.Convocatorias.AsNoTracking().Where(c => c.JugadorId == id)
            .Select(c => new { c.EncuentroId, c.Convocado, c.Asiste, c.RespondidoAt }).ToListAsync(ct);
        var cons = await db.Consentimientos.AsNoTracking().Where(c => c.JugadorId == id)
            .Select(c => new { c.OtorgadoEn, c.RetiradoEn, c.VersionTexto }).FirstOrDefaultAsync(ct);
        return new()
        {
            ["ficha"] = new Dictionary<string, object?>
            {
                ["id"] = j.Id, ["organizacion_id"] = j.OrganizacionId, ["nombre"] = j.Nombre, ["apellidos"] = j.Apellidos, ["fecha_nacimiento"] = j.FechaNacimiento,
                ["genero"] = j.Genero?.ToCodigo(), ["nivel"] = j.Nivel, ["mano_dominante"] = j.ManoDominante?.ToCodigo(), ["created_at"] = j.CreatedAt,
            },
            ["organizacion"] = j.Organizacion?.Nombre,
            ["equipos"] = equipos.Select(m => new Dictionary<string, object?> { ["equipo"] = m.Nombre, ["deporte"] = m.Deporte.ToCodigo(), ["fecha_alta"] = m.FechaAlta, ["capitan"] = m.Capitan }).ToList(),
            ["partidos_jugados"] = await db.PartidosJugadores.CountAsync(p => p.JugadorId == id, ct),
            ["convocatorias"] = convs.Select(c => new Dictionary<string, object?> { ["encuentro_id"] = c.EncuentroId, ["convocado"] = c.Convocado, ["asiste"] = c.Asiste, ["respondido_at"] = c.RespondidoAt }).ToList(),
            ["consentimiento_tutor"] = cons is null ? null : new Dictionary<string, object?> { ["otorgado_en"] = cons.OtorgadoEn, ["retirado_en"] = cons.RetiradoEn, ["version_texto"] = cons.VersionTexto },
        };
    }

    /// <summary>Sin jugador: todos los datos de quien llama. Con jugador: solo esa ficha (él, su tutor o la administración de su escuela).</summary>
    public async Task<Dictionary<string, object?>> ExportarAsync(Guid uid, Guid? jugador, CancellationToken ct)
    {
        var ahora = clock.GetUtcNow();
        if (jugador is { } jid)
        {
            if (!await PuedeSobreJugadorAsync(uid, jid, ct)) throw NegocioException.Prohibido("Sin permiso para exportar los datos de este jugador.");
            return new() { ["generado_en"] = ahora, ["jugador"] = await DatosJugadorAsync(jid, ct) };
        }
        var u = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(x => x.Id == uid, ct) ?? throw NegocioException.Prohibido();
        var roles = await db.AsignacionesRol.AsNoTracking().Where(a => a.UsuarioId == uid)
            .Select(a => new { Rol = a.Rol.Codigo, Org = a.Organizacion == null ? null : a.Organizacion.Nombre, a.CreatedAt }).ToListAsync(ct);
        var propia = await db.Jugadores.Where(x => x.UsuarioId == uid).Select(x => x.Id).FirstOrDefaultAsync(ct);
        var hijos = new List<Dictionary<string, object?>>();
        foreach (var h in await db.TutoresJugador.Where(t => t.TutorUsuarioId == uid).Select(t => t.JugadorId).ToListAsync(ct)) hijos.Add(await DatosJugadorAsync(h, ct));
        return new()
        {
            ["generado_en"] = ahora,
            ["cuenta"] = new Dictionary<string, object?> { ["email"] = u.Email, ["nombre"] = u.Nombre, ["apellidos"] = u.Apellidos, ["telefono"] = u.Telefono, ["alta"] = u.CreatedAt },
            ["roles"] = roles.Select(a => new Dictionary<string, object?> { ["rol"] = a.Rol, ["organizacion"] = a.Org, ["desde"] = a.CreatedAt }).ToList(),
            ["preferencias_notificacion"] = (await db.NotificacionesPreferencias.AsNoTracking().Where(p => p.UsuarioId == uid).OrderBy(p => p.Tipo).Select(p => new { p.Tipo, p.App, p.Email }).ToListAsync(ct))
                .Select(p => new Dictionary<string, object?> { ["tipo"] = p.Tipo, ["app"] = p.App, ["email"] = p.Email }).ToList(),
            ["mi_ficha"] = propia == Guid.Empty ? null : await DatosJugadorAsync(propia, ct),
            ["hijos"] = hijos,
        };
    }

    // ───────── Supresión ─────────
    private async Task<bool> PuedeSobreJugadorAsync(Guid uid, Guid jugador, CancellationToken ct)
    {
        if (await EsYoAsync(uid, jugador, ct) || await EsTutorDeAsync(uid, jugador, ct)) return true;
        var org = await db.Jugadores.Where(j => j.Id == jugador).Select(j => j.OrganizacionId).FirstOrDefaultAsync(ct);
        return org is { } o && await acceso.AdminOrgAsync(uid, o, ct);
    }

    /// <summary>Borra la ficha si nunca se usó; si ya consta en partidos la anonimiza y conserva el resultado deportivo.</summary>
    private async Task SuprimirJugadorAsync(Guid id, CancellationToken ct)
    {
        var pendientes = await db.Invitaciones.Where(i => i.JugadorId == id && i.AplicadaEn == null).ToListAsync(ct);
        db.Invitaciones.RemoveRange(pendientes);
        var j = await db.Jugadores.FirstOrDefaultAsync(x => x.Id == id, ct);
        if (j is null) return;
        if (!await db.PartidosJugadores.AnyAsync(p => p.JugadorId == id, ct))
        {
            db.Convocatorias.RemoveRange(await db.Convocatorias.Where(c => c.JugadorId == id).ToListAsync(ct));
            db.EquiposMiembros.RemoveRange(await db.EquiposMiembros.Where(m => m.JugadorId == id).ToListAsync(ct));
            db.TutoresJugador.RemoveRange(await db.TutoresJugador.Where(t => t.JugadorId == id).ToListAsync(ct));
            db.Consentimientos.RemoveRange(await db.Consentimientos.Where(c => c.JugadorId == id).ToListAsync(ct));
            db.AceptacionesTextoLegal.RemoveRange(await db.AceptacionesTextoLegal.Where(a => a.JugadorId == id).ToListAsync(ct));
            // Las invitaciones ya aplicadas conservan el vínculo histórico: se desligan de la ficha.
            foreach (var i in await db.Invitaciones.Where(i => i.JugadorId == id).ToListAsync(ct)) i.JugadorId = null;
            db.Jugadores.Remove(j);
        }
        else
        {
            db.TutoresJugador.RemoveRange(await db.TutoresJugador.Where(t => t.JugadorId == id).ToListAsync(ct));
            db.Consentimientos.RemoveRange(await db.Consentimientos.Where(c => c.JugadorId == id).ToListAsync(ct));
            db.AceptacionesTextoLegal.RemoveRange(await db.AceptacionesTextoLegal.Where(a => a.JugadorId == id).ToListAsync(ct));
            j.Nombre = "Jugador eliminado"; j.Apellidos = null; j.FechaNacimiento = null; j.Genero = null; j.Nivel = null; j.ManoDominante = null; j.UsuarioId = null;
        }
    }

    public async Task AnonimizarJugadorAsync(Guid uid, Guid jugador, CancellationToken ct)
    {
        if (!await db.Jugadores.AnyAsync(j => j.Id == jugador, ct)) throw NegocioException.NoEncontrado("Jugador no encontrado.");
        if (!await PuedeSobreJugadorAsync(uid, jugador, ct)) throw NegocioException.Prohibido("Sin permiso para eliminar los datos de este jugador.");
        await SuprimirJugadorAsync(jugador, ct);
        await db.SaveChangesAsync(ct);
    }

    /// <summary>El usuario borra su cuenta y sus datos personales.</summary>
    public async Task EliminarMiCuentaAsync(Guid uid, CancellationToken ct)
    {
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Id == uid, ct) ?? throw NegocioException.Prohibido();
        if (await acceso.EsAdminAsync(uid, ct)) throw NegocioException.Conflicto("ADMIN_NO_ELIMINABLE", "La cuenta de administrador de la plataforma no se puede eliminar desde la app.");
        if (await db.Competiciones.AnyAsync(c => c.OrganizadorId == uid, ct))
            throw NegocioException.Conflicto("ORGANIZA_LIGAS", "Organizas ligas: transfiérelas o elimínalas antes de borrar tu cuenta.");
        var orgs = await db.AsignacionesRol.Where(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMIN_ESCUELAS" && a.OrganizacionId != null).Select(a => a.OrganizacionId!.Value).ToListAsync(ct);
        foreach (var org in orgs)
            if (!await db.AsignacionesRol.AnyAsync(a => a.OrganizacionId == org && a.Rol.Codigo == "ADMIN_ESCUELAS" && a.UsuarioId != uid, ct))
                throw NegocioException.Conflicto("UNICO_ADMIN", "Eres el único administrador de tu organización: nombra a otro antes de borrar tu cuenta.");

        // Mi ficha y las de mis hijos: se borran o se anonimizan. Las de hijos con otro tutor se conservan.
        foreach (var j in await db.Jugadores.Where(x => x.UsuarioId == uid).Select(x => x.Id).ToListAsync(ct)) await SuprimirJugadorAsync(j, ct);
        foreach (var j in await db.TutoresJugador.Where(t => t.TutorUsuarioId == uid && !db.TutoresJugador.Any(x => x.JugadorId == t.JugadorId && x.TutorUsuarioId != uid))
                     .Select(t => t.JugadorId).ToListAsync(ct)) await SuprimirJugadorAsync(j, ct);
        await db.SaveChangesAsync(ct);

        db.Invitaciones.RemoveRange(await db.Invitaciones.Where(i => i.Email == u.Email && i.AplicadaEn == null).ToListAsync(ct));
        db.TutoresJugador.RemoveRange(await db.TutoresJugador.Where(t => t.TutorUsuarioId == uid).ToListAsync(ct));
        db.AsignacionesRol.RemoveRange(await db.AsignacionesRol.Where(a => a.UsuarioId == uid).ToListAsync(ct));
        db.EntrenadoresEquipo.RemoveRange(await db.EntrenadoresEquipo.Where(e => e.UsuarioId == uid).ToListAsync(ct));
        foreach (var e in await db.Entrenos.Where(e => e.CreadoPor == uid).ToListAsync(ct)) e.CreadoPor = null;
        foreach (var c in await db.Convocatorias.Where(c => c.RespondidoPor == uid).ToListAsync(ct)) c.RespondidoPor = null;
        foreach (var c in await db.Consentimientos.Where(c => c.TutorUsuarioId == uid).ToListAsync(ct)) c.TutorUsuarioId = null;
        db.Notificaciones.RemoveRange(await db.Notificaciones.Where(n => n.UsuarioId == uid).ToListAsync(ct));
        db.NotificacionesPreferencias.RemoveRange(await db.NotificacionesPreferencias.Where(p => p.UsuarioId == uid).ToListAsync(ct));
        db.Usuarios.Remove(u);
        await db.SaveChangesAsync(ct);
    }
}
