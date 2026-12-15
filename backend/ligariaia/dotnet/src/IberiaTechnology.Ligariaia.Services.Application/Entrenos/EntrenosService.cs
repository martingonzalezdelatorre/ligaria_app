using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Entrenos;

/// <summary>Entrenos de los equipos y convocatorias a partidos (familias y entrenadores).</summary>
/// <remarks>Los avisos (notificaciones) que enviaba Supabase al crear un entreno o convocar se portan con el módulo de notificaciones.</remarks>
public sealed class EntrenosService(IAppDbContext db, Acceso acceso, TimeProvider clock, Notificaciones.Notificador? avisos = null)
{
    // ───────── Permisos (app.gestiona_entrenos / participa_en_equipo / puede_responder) ─────────
    private async Task<bool> GestionaEntrenosAsync(Guid uid, Guid equipo, CancellationToken ct)
    {
        if (await acceso.EsAdminAsync(uid, ct) || await acceso.EntrenaEquipoAsync(uid, equipo, ct)) return true;
        var org = await db.Equipos.Where(e => e.Id == equipo).Select(e => (Guid?)e.OrganizacionId).FirstOrDefaultAsync(ct);
        return org is { } o && await acceso.AdminOrgAsync(uid, o, ct);
    }

    private static bool Mayor(DateOnly? nac, DateOnly hoy) => nac is { } n && n <= hoy.AddYears(-18);

    // ───────── Entrenos ─────────
    public async Task<List<EntrenoDto>> MisEntrenosAsync(Guid uid, CancellationToken ct)
    {
        var admin = await acceso.EsAdminAsync(uid, ct);
        var orgsAdmin = await db.AsignacionesRol.Where(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMIN_ESCUELAS" && a.OrganizacionId != null)
            .Select(a => a.OrganizacionId!.Value).ToListAsync(ct);
        var f = await db.Entrenos.AsNoTracking().Where(en =>
                admin
                || db.EntrenadoresEquipo.Any(x => x.EquipoId == en.EquipoId && x.UsuarioId == uid)
                || orgsAdmin.Contains(en.Equipo.OrganizacionId)
                || db.EquiposMiembros.Any(m => m.EquipoId == en.EquipoId
                    && (m.Jugador.UsuarioId == uid || db.TutoresJugador.Any(t => t.JugadorId == m.JugadorId && t.TutorUsuarioId == uid))))
            .Select(en => new { en.Id, en.EquipoId, Equipo = en.Equipo.Nombre, en.Equipo.OrganizacionId, en.FechaHora, en.DuracionMin, en.Lugar, en.Notas })
            .ToListAsync(ct);
        return f.OrderBy(x => x.FechaHora).Select(x => new EntrenoDto(x.Id, x.EquipoId, x.Equipo, x.OrganizacionId, x.FechaHora, x.DuracionMin, x.Lugar, x.Notas)).ToList();
    }

    private static string? Texto(string? s, int max, string campo)
    {
        var t = s?.Trim();
        if (string.IsNullOrEmpty(t)) return null;
        if (t.Length > max) throw NegocioException.Invalido($"{campo} demasiado largo (máx. {max}).");
        return t;
    }

    private static void Validar(EntrenoRequest r)
    {
        if (r.DuracionMin is { } d && (d < 5 || d > 600)) throw NegocioException.Invalido("La duración debe estar entre 5 y 600 minutos.");
    }

    public async Task<Guid> CrearEntrenoAsync(Guid uid, EntrenoRequest r, CancellationToken ct)
    {
        Validar(r);
        if (!await db.Equipos.AnyAsync(e => e.Id == r.EquipoId, ct)) throw NegocioException.NoEncontrado("Equipo no encontrado.");
        if (!await GestionaEntrenosAsync(uid, r.EquipoId, ct)) throw NegocioException.Prohibido("Sin permiso para asignar entrenos a este equipo.");
        var e = new Entreno
        {
            Id = Guid.NewGuid(), EquipoId = r.EquipoId, CreadoPor = uid, FechaHora = r.FechaHora, DuracionMin = (short?)r.DuracionMin,
            Lugar = Texto(r.Lugar, 120, "Lugar"), Notas = Texto(r.Notas, 1000, "Notas"), CreatedAt = clock.GetUtcNow(),
        };
        db.Entrenos.Add(e);
        if (e.FechaHora >= clock.GetUtcNow()) await AvisarEntrenoAsync("Nuevo entreno", e, uid, ct);
        await db.SaveChangesAsync(ct);
        return e.Id;
    }

    public async Task ActualizarEntrenoAsync(Guid uid, Guid id, EntrenoRequest r, CancellationToken ct)
    {
        Validar(r);
        var e = await db.Entrenos.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw NegocioException.NoEncontrado("Entreno no encontrado.");
        // Hay que gestionar tanto el equipo actual como el nuevo (with check de la política).
        if (!await GestionaEntrenosAsync(uid, e.EquipoId, ct) || !await GestionaEntrenosAsync(uid, r.EquipoId, ct))
            throw NegocioException.Prohibido("Sin permiso para modificar este entreno.");
        var antes = (e.EquipoId, e.FechaHora, e.DuracionMin, e.Lugar, e.Notas);
        e.EquipoId = r.EquipoId; e.FechaHora = r.FechaHora; e.DuracionMin = (short?)r.DuracionMin;
        e.Lugar = Texto(r.Lugar, 120, "Lugar"); e.Notas = Texto(r.Notas, 1000, "Notas");
        if (antes != (e.EquipoId, e.FechaHora, e.DuracionMin, e.Lugar, e.Notas) && (antes.FechaHora >= clock.GetUtcNow() || e.FechaHora >= clock.GetUtcNow()))
            await AvisarEntrenoAsync("Entreno modificado", e, uid, ct);
        await db.SaveChangesAsync(ct);
    }

    public async Task EliminarEntrenoAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var e = await db.Entrenos.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw NegocioException.NoEncontrado("Entreno no encontrado.");
        if (!await GestionaEntrenosAsync(uid, e.EquipoId, ct)) throw NegocioException.Prohibido("Sin permiso para borrar este entreno.");
        if (e.FechaHora >= clock.GetUtcNow()) await AvisarEntrenoAsync("Entreno cancelado", e, uid, ct);
        db.Entrenos.Remove(e);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Avisos ─────────
    private async Task AvisarEntrenoAsync(string titulo, Entreno e, Guid uid, CancellationToken ct)
    {
        if (avisos is null) return;
        var equipo = await db.Equipos.AsNoTracking().Where(q => q.Id == e.EquipoId).Select(q => q.Nombre).FirstOrDefaultAsync(ct);
        if (equipo is null) return;
        await avisos.AvisarEquiposAsync([e.EquipoId], Notificaciones.Notificador.Tipos.Entreno, titulo,
            $"{equipo}: {Notificaciones.Notificador.Cuando(e.FechaHora)}{(string.IsNullOrEmpty(e.Lugar) ? "" : " · " + e.Lugar)}.",
            new Dictionary<string, object?> { ["ruta"] = "entreno", ["equipo_id"] = e.EquipoId }, uid, ct);
    }

    /// <summary>«Local - Visitante (12/03/2026 a las 18:00)».</summary>
    private async Task<string> TextoPartidoAsync(Guid encuentro, CancellationToken ct)
    {
        var p = await db.Encuentros.AsNoTracking().Where(x => x.Id == encuentro)
            .Select(x => new { x.FechaHora, L = x.LocalInscripcion.Equipo.Nombre, V = x.VisitanteInscripcion!.Equipo.Nombre }).FirstOrDefaultAsync(ct);
        return p is null ? "" : $"{p.L} - {p.V}" + (p.FechaHora is { } f ? $" ({Notificaciones.Notificador.Cuando(f)})" : "");
    }

    // ───────── Convocatorias ─────────
    /// <summary>¿Admite convocatoria este partido para este equipo? Pendiente o aplazado, y aún sin fecha pasada.</summary>
    private IQueryable<Encuentro> Abiertos() => db.Encuentros.Where(en =>
        (en.Estado == EncuentroEstado.Programado || en.Estado == EncuentroEstado.Aplazado)
        && (en.FechaHora == null || en.FechaHora > clock.GetUtcNow()));

    private Task<bool> PartidoAbiertoAsync(Guid encuentro, Guid equipo, CancellationToken ct) =>
        Abiertos().AnyAsync(en => en.Id == encuentro
            && (en.LocalInscripcion.EquipoId == equipo || (en.VisitanteInscripcion != null && en.VisitanteInscripcion.EquipoId == equipo)), ct);

    private async Task<bool> PuedeResponderAsync(Guid uid, Guid jugador, CancellationToken ct)
    {
        if (await db.TutoresJugador.AnyAsync(t => t.JugadorId == jugador && t.TutorUsuarioId == uid, ct)) return true;
        var j = await db.Jugadores.AsNoTracking().Where(x => x.Id == jugador && x.UsuarioId == uid).Select(x => new { x.FechaNacimiento }).FirstOrDefaultAsync(ct);
        return j is not null && (j.FechaNacimiento is null || Mayor(j.FechaNacimiento, DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime)));
    }

    /// <summary>Convocatorias de un partido abierto; sin partido, aquellas a las que puedo responder.</summary>
    public async Task<List<ConvocatoriaDto>> ConvocatoriasAsync(Guid uid, Guid? encuentro, CancellationToken ct)
    {
        var admin = await acceso.EsAdminAsync(uid, ct);
        var orgsAdmin = await db.AsignacionesRol.Where(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMIN_ESCUELAS" && a.OrganizacionId != null)
            .Select(a => a.OrganizacionId!.Value).ToListAsync(ct);
        var hoy = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);
        var filas = await (
            from en in Abiertos().Where(x => encuentro == null || x.Id == encuentro)
            from i in db.Inscripciones.Where(i => i.Id == en.LocalInscripcionId || i.Id == en.VisitanteInscripcionId)
            join m in db.EquiposMiembros on i.EquipoId equals m.EquipoId
            join cv in db.Convocatorias.Where(c => true) on new { en.Id, m.JugadorId, m.EquipoId } equals new { Id = cv.EncuentroId, cv.JugadorId, cv.EquipoId } into cvs
            from c in cvs.DefaultIfEmpty()
            select new
            {
                Encuentro = en.Id, Equipo = i.EquipoId, EquipoNombre = i.Equipo.Nombre, Org = i.Equipo.OrganizacionId,
                Jug = m.Jugador.Id, m.Jugador.Nombre, m.Jugador.Apellidos, m.Jugador.UsuarioId, m.Jugador.FechaNacimiento,
                Convocado = c != null && c.Convocado, Asiste = c == null ? null : c.Asiste,
                Tutor = db.TutoresJugador.Any(t => t.JugadorId == m.JugadorId && t.TutorUsuarioId == uid),
                Gestiona = admin || orgsAdmin.Contains(i.Equipo.OrganizacionId) || db.EntrenadoresEquipo.Any(x => x.EquipoId == i.EquipoId && x.UsuarioId == uid),
            }).AsNoTracking().ToListAsync(ct);

        string Mostrado(string n, string? a) => string.IsNullOrWhiteSpace(a) ? n.Trim() : $"{n.Trim()} {char.ToUpperInvariant(a.Trim()[0])}.";
        return filas.Select(f =>
        {
            var yo = f.UsuarioId == uid;
            var puede = f.Tutor || (yo && (f.FechaNacimiento is null || Mayor(f.FechaNacimiento, hoy)));
            return (f, yo, puede);
        })
        .Where(x => x.f.Gestiona || x.yo || x.f.Tutor)
        .Where(x => encuentro is not null || x.puede)
        .OrderBy(x => Mostrado(x.f.Nombre, x.f.Apellidos), StringComparer.OrdinalIgnoreCase)
        .Select(x => new ConvocatoriaDto(x.f.Encuentro, x.f.Equipo, x.f.EquipoNombre, x.f.Jug, Mostrado(x.f.Nombre, x.f.Apellidos),
            x.f.Convocado, x.f.Asiste, x.yo || x.f.Tutor, x.puede, x.f.Gestiona)).ToList();
    }

    public async Task ResponderAsync(Guid uid, Guid encuentro, ResponderConvocatoriaRequest r, CancellationToken ct)
    {
        if (!await PuedeResponderAsync(uid, r.JugadorId, ct)) throw NegocioException.Prohibido("Sin permiso: responde la madre, el padre o el tutor.");
        Guid? equipo = null;
        foreach (var eq in await db.EquiposMiembros.Where(m => m.JugadorId == r.JugadorId).Select(m => m.EquipoId).ToListAsync(ct))
            if (await PartidoAbiertoAsync(encuentro, eq, ct)) { equipo = eq; break; }
        if (equipo is null) throw NegocioException.Invalido("Este partido ya no admite respuestas.");
        var c = await db.Convocatorias.FirstOrDefaultAsync(x => x.EncuentroId == encuentro && x.JugadorId == r.JugadorId, ct);
        var antesAsiste = c?.Asiste;
        if (c is null) db.Convocatorias.Add(c = new Convocatoria { EncuentroId = encuentro, JugadorId = r.JugadorId, EquipoId = equipo.Value });
        c.EquipoId = equipo.Value; c.Asiste = r.Asiste; c.RespondidoPor = uid; c.RespondidoAt = clock.GetUtcNow();
        if (avisos is not null && antesAsiste != r.Asiste)
        {
            var nom = await db.Jugadores.Where(j => j.Id == r.JugadorId).Select(j => j.Nombre).FirstAsync(ct);
            var texto = await TextoPartidoAsync(encuentro, ct);
            var datos = new Dictionary<string, object?> { ["ruta"] = "encuentro", ["encuentro_id"] = encuentro };
            foreach (var u in await db.EntrenadoresEquipo.Where(en => en.EquipoId == equipo.Value).Select(en => en.UsuarioId).ToListAsync(ct))
                await avisos.AvisarAsync(u, Notificaciones.Notificador.Tipos.Convocatoria, r.Asiste ? $"{nom} asistirá" : $"{nom} no puede asistir", texto, datos, uid, ct);
        }
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Fija la lista de convocados de un equipo (los que no estén en ella dejan de estarlo).</summary>
    public async Task ConvocarAsync(Guid uid, Guid encuentro, ConvocarRequest r, CancellationToken ct)
    {
        if (!await GestionaEntrenosAsync(uid, r.EquipoId, ct)) throw NegocioException.Prohibido("Sin permiso para convocar en este equipo.");
        if (!await PartidoAbiertoAsync(encuentro, r.EquipoId, ct)) throw NegocioException.Invalido("Este partido ya no admite convocatoria.");
        var lista = (r.Jugadores ?? []).Distinct().ToList();
        var miembros = await db.EquiposMiembros.Where(m => m.EquipoId == r.EquipoId).Select(m => m.JugadorId).ToListAsync(ct);
        if (lista.Any(j => !miembros.Contains(j))) throw NegocioException.Invalido("Algún jugador no es de este equipo.");
        var existentes = await db.Convocatorias.Where(c => c.EncuentroId == encuentro && (c.EquipoId == r.EquipoId || lista.Contains(c.JugadorId))).ToListAsync(ct);
        foreach (var c in existentes.Where(c => c.EquipoId == r.EquipoId && !lista.Contains(c.JugadorId))) c.Convocado = false;
        var yaConvocados = existentes.Where(c => c.Convocado).Select(c => c.JugadorId).ToHashSet();
        foreach (var j in lista)
        {
            var c = existentes.FirstOrDefault(x => x.JugadorId == j);
            if (c is null) db.Convocatorias.Add(new Convocatoria { EncuentroId = encuentro, JugadorId = j, EquipoId = r.EquipoId, Convocado = true });
            else { c.Convocado = true; c.EquipoId = r.EquipoId; }
        }
        if (avisos is not null)
        {
            var texto = await TextoPartidoAsync(encuentro, ct);
            var datos = new Dictionary<string, object?> { ["ruta"] = "encuentro", ["encuentro_id"] = encuentro };
            foreach (var j in lista.Where(j => !yaConvocados.Contains(j)))
            {
                var nom = await db.Jugadores.Where(x => x.Id == j).Select(x => x.Nombre).FirstAsync(ct);
                var destinos = (await db.TutoresJugador.Where(t => t.JugadorId == j).Select(t => t.TutorUsuarioId).ToListAsync(ct)).ToList();
                if (await db.Jugadores.Where(x => x.Id == j).Select(x => x.UsuarioId).FirstAsync(ct) is { } ju) destinos.Add(ju);
                foreach (var u in destinos.Distinct())
                    await avisos.AvisarAsync(u, Notificaciones.Notificador.Tipos.Convocatoria, $"{nom}: convocatoria por confirmar", texto, datos, uid, ct);
            }
        }
        await db.SaveChangesAsync(ct);
    }
}
