using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Familia;

/// <summary>Fichas, equipos de la familia, tutores (padres, madres, tutores legales) y alta de hijos.</summary>
public sealed class FamiliaService(IAppDbContext db, Acceso acceso, IInvitacionFamiliaNotifier notifier, TimeProvider clock)
{
    private static readonly System.Text.RegularExpressions.Regex EmailRx = new(@"^[^@\s]+@[^@\s]+\.[^@\s]+$");

    private DateOnly Hoy => DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);
    private bool Mayor(DateOnly? nac) => nac is { } n && n <= Hoy.AddYears(-18);

    private static string? Recorta(string? s, int max) { var t = s?.Trim(); return string.IsNullOrEmpty(t) ? null : t[..Math.Min(t.Length, max)]; }

    public const int MaxTutores = 2;

    private static NegocioException DemasiadosTutores() =>
        NegocioException.Conflicto("TUTORES_MAXIMO", $"Un jugador puede tener como máximo {MaxTutores} tutores.");

    /// <summary>Impide un tercer tutor: cuentan los vinculados y las invitaciones pendientes. Repetir uno que ya está no ocupa hueco.</summary>
    internal static async Task ExigirHuecoTutorAsync(IAppDbContext db, Guid jugador, string mail, CancellationToken ct)
    {
        var vinculados = await db.TutoresJugador.Where(t => t.JugadorId == jugador).Select(t => t.Tutor.Email).ToListAsync(ct);
        var pendientes = await db.Invitaciones.Where(i => i.JugadorId == jugador && i.AplicadaEn == null && i.Rol.Codigo == "TUTOR").Select(i => i.Email).ToListAsync(ct);
        var actuales = vinculados.Concat(pendientes).ToHashSet(StringComparer.OrdinalIgnoreCase);
        if (!actuales.Contains(mail) && actuales.Count >= MaxTutores) throw DemasiadosTutores();
    }

    // ───────── Lecturas del propio usuario ─────────
    public async Task<List<MiEquipoDto>> MisEquiposAsync(Guid uid, CancellationToken ct)
    {
        var propios = await db.EntrenadoresEquipo.Where(x => x.UsuarioId == uid).Select(x => new { x.EquipoId, Rol = "entrenador" }).ToListAsync(ct);
        var alumno = await db.EquiposMiembros.Where(m => m.Jugador.UsuarioId == uid).Select(m => new { m.EquipoId, Rol = "alumno" }).ToListAsync(ct);
        var tutor = await db.EquiposMiembros.Where(m => db.TutoresJugador.Any(t => t.JugadorId == m.JugadorId && t.TutorUsuarioId == uid))
            .Select(m => new { m.EquipoId, Rol = "tutor" }).ToListAsync(ct);
        var mis = propios.Concat(alumno).Concat(tutor).Distinct().ToList();
        var ids = mis.Select(x => x.EquipoId).Distinct().ToList();
        var equipos = await db.Equipos.AsNoTracking().Where(e => ids.Contains(e.Id)).Select(e => new { e.Id, e.Nombre, e.OrganizacionId, Org = e.Organizacion.Nombre }).ToListAsync(ct);
        var ligas = await db.Inscripciones.AsNoTracking()
            .Where(i => ids.Contains(i.EquipoId) && i.Estado == InscripcionEstado.Aceptada && i.Categoria.Competicion.Estado != CompeticionEstado.Cancelada)
            .Select(i => new { i.EquipoId, CompId = i.Categoria.CompeticionId, Comp = i.Categoria.Competicion.Nombre }).ToListAsync(ct);
        var res = new List<MiEquipoDto>();
        foreach (var m in mis)
        {
            var e = equipos.First(x => x.Id == m.EquipoId);
            var l = ligas.Where(x => x.EquipoId == m.EquipoId).ToList();
            if (l.Count == 0) res.Add(new(e.Id, e.Nombre, e.OrganizacionId, e.Org, m.Rol, null, null));
            else foreach (var x in l) res.Add(new(e.Id, e.Nombre, e.OrganizacionId, e.Org, m.Rol, x.CompId, x.Comp));
        }
        return res;
    }

    public async Task<List<FichaDto>> MisFichasAsync(Guid uid, CancellationToken ct)
    {
        var f = await db.Jugadores.AsNoTracking()
            .Where(j => j.UsuarioId == uid || db.TutoresJugador.Any(t => t.JugadorId == j.Id && t.TutorUsuarioId == uid))
            .Select(j => new { j.Id, j.OrganizacionId, Org = j.Organizacion == null ? null : j.Organizacion.Nombre, j.Nombre, j.Apellidos, j.FechaNacimiento, j.Genero, j.Nivel, j.ManoDominante, Propia = j.UsuarioId == uid })
            .ToListAsync(ct);
        return f.OrderBy(x => x.Nombre, StringComparer.OrdinalIgnoreCase).Select(x => new FichaDto(x.Id, x.OrganizacionId, x.Org, x.Nombre, x.Apellidos ?? "", x.FechaNacimiento,
            x.Genero?.ToCodigo(), x.Nivel, x.ManoDominante?.ToCodigo(), x.Propia ? "propia" : "tutor")).ToList();
    }

    public async Task<List<JugadorMioDto>> MisJugadoresPorEquipoAsync(Guid uid, CancellationToken ct)
    {
        var f = await db.EquiposMiembros.AsNoTracking()
            .Where(m => m.Jugador.UsuarioId == uid || db.TutoresJugador.Any(t => t.JugadorId == m.JugadorId && t.TutorUsuarioId == uid))
            .Select(m => new { m.EquipoId, m.JugadorId, m.Jugador.Nombre, Propia = m.Jugador.UsuarioId == uid }).ToListAsync(ct);
        return f.OrderBy(x => x.Nombre, StringComparer.OrdinalIgnoreCase).Select(x => new JugadorMioDto(x.EquipoId, x.JugadorId, x.Nombre, x.Propia ? "propia" : "tutor")).ToList();
    }

    // ───────── Tutores (los ve quien administra la organización del jugador) ─────────
    private async Task<Guid> OrgDeJugadorAsync(Guid jugador, CancellationToken ct) =>
        await db.Jugadores.Where(j => j.Id == jugador).Select(j => j.OrganizacionId).FirstOrDefaultAsync(ct)
        ?? throw NegocioException.Invalido("El jugador no pertenece a ninguna organización.");

    public async Task<List<TutorDto>> TutoresDeAsync(Guid uid, IReadOnlyList<Guid> jugadores, CancellationToken ct)
    {
        if (jugadores.Count == 0) return [];
        var admin = await acceso.EsAdminAsync(uid, ct);
        var orgs = await db.AsignacionesRol.Where(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMIN_ESCUELAS" && a.OrganizacionId != null).Select(a => a.OrganizacionId!.Value).ToListAsync(ct);
        var propios = await db.Jugadores.Where(j => jugadores.Contains(j.Id) && j.OrganizacionId != null && (admin || orgs.Contains(j.OrganizacionId.Value))).Select(j => j.Id).ToListAsync(ct);
        var vinc = await db.TutoresJugador.AsNoTracking().Where(t => propios.Contains(t.JugadorId))
            .Select(t => new TutorDto(t.JugadorId, t.TutorUsuarioId,
                (t.Tutor.Nombre + " " + t.Tutor.Apellidos).Trim() == "" ? t.Tutor.Email : (t.Tutor.Nombre + " " + t.Tutor.Apellidos).Trim(),
                t.Tutor.Email, t.Tutor.Telefono, t.Parentesco, "vinculado")).ToListAsync(ct);
        var pend = await db.Invitaciones.AsNoTracking().Where(i => i.JugadorId != null && propios.Contains(i.JugadorId.Value) && i.AplicadaEn == null && i.Rol.Codigo == "TUTOR")
            .Select(i => new TutorDto(i.JugadorId!.Value, null, i.NombreContacto ?? i.Email, i.Email, i.TelefonoContacto, i.Parentesco, "pendiente")).ToListAsync(ct);
        return [.. vinc, .. pend];
    }

    /// <summary>Crea (o aplica) la invitación de tutor. Devuelve "vinculado" si el correo ya tenía cuenta, o "pendiente".</summary>
    private async Task<string> AnadirTutorIntAsync(Guid jugador, Guid org, TutorNuevoRequest t, CancellationToken ct)
    {
        var mail = (t.Email ?? "").Trim().ToLowerInvariant();
        if (!EmailRx.IsMatch(mail)) throw NegocioException.Invalido("El email del tutor no es válido.");
        var rol = await db.Roles.FirstAsync(r => r.Codigo == "TUTOR", ct);
        if (await db.Invitaciones.AnyAsync(i => i.JugadorId == jugador && i.Email == mail && i.RolId == rol.Id && i.AplicadaEn == null, ct)
            || await db.TutoresJugador.AnyAsync(x => x.JugadorId == jugador && x.Tutor.Email == mail, ct))
            throw NegocioException.Conflicto("TUTOR_DUPLICADO", "Ese tutor ya está asociado al jugador.");
        await ExigirHuecoTutorAsync(db, jugador, mail, ct);
        var ahora = clock.GetUtcNow();
        var inv = new Invitacion
        {
            Id = Guid.NewGuid(), OrganizacionId = org, Email = mail, RolId = rol.Id, JugadorId = jugador, CreatedAt = ahora, CaducaEn = ahora.AddDays(30),
            Parentesco = Recorta(t.Parentesco, 40), NombreContacto = Recorta(t.Nombre, 160), TelefonoContacto = Recorta(t.Telefono, 40),
        };
        db.Invitaciones.Add(inv);
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Email == mail, ct);
        if (u is null) return "pendiente";
        await AplicarTutorAsync(inv, u, rol.Id, ct);
        return "vinculado";
    }

    private async Task AplicarTutorAsync(Invitacion inv, Usuario u, short rolId, CancellationToken ct)
    {
        if (!await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == u.Id && a.RolId == rolId && a.OrganizacionId == inv.OrganizacionId && a.CompeticionId == null, ct))
            db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u.Id, RolId = rolId, OrganizacionId = inv.OrganizacionId, CreatedAt = clock.GetUtcNow() });
        var tj = await db.TutoresJugador.FirstOrDefaultAsync(x => x.TutorUsuarioId == u.Id && x.JugadorId == inv.JugadorId!.Value, ct);
        if (tj is null) db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = u.Id, JugadorId = inv.JugadorId!.Value, Parentesco = inv.Parentesco });
        else tj.Parentesco ??= inv.Parentesco;
        if (u.Telefono is null && inv.TelefonoContacto is not null) u.Telefono = inv.TelefonoContacto;
        inv.AplicadaEn = clock.GetUtcNow();
    }

    public async Task<Guid> CrearJugadorConTutoresAsync(Guid uid, Guid org, CrearJugadorConTutoresRequest r, CancellationToken ct)
    {
        await acceso.ExigirAdminOrgAsync(uid, org, ct);
        var nombre = Recorta(r.Nombre, 120) ?? throw NegocioException.Invalido("El nombre es obligatorio.");
        if (r.FechaNacimiento > Hoy) throw NegocioException.Invalido("Fecha de nacimiento no válida.");
        var j = new Jugador { Id = Guid.NewGuid(), OrganizacionId = org, Nombre = nombre, Apellidos = Recorta(r.Apellidos, 120), FechaNacimiento = r.FechaNacimiento, CreatedAt = clock.GetUtcNow() };
        db.Jugadores.Add(j);
        if (r.Tutores?.Count > MaxTutores) throw DemasiadosTutores(); // aún sin guardar: la consulta no los contaría
        var vistos = new HashSet<string>();
        foreach (var t in r.Tutores ?? [])
        {
            if (!vistos.Add((t.Email ?? "").Trim().ToLowerInvariant())) throw NegocioException.Conflicto("TUTOR_DUPLICADO", "Ese tutor ya está asociado al jugador.");
            await AnadirTutorIntAsync(j.Id, org, t, ct);
        }
        await db.SaveChangesAsync(ct); // todo o nada
        return j.Id;
    }

    public async Task<string> AnadirTutorAsync(Guid uid, Guid jugador, TutorNuevoRequest t, CancellationToken ct)
    {
        var org = await OrgDeJugadorAsync(jugador, ct);
        if (!await acceso.AdminOrgAsync(uid, org, ct)) throw NegocioException.Prohibido("Sin permiso para asociar tutores a este jugador.");
        var estado = await AnadirTutorIntAsync(jugador, org, t, ct);
        await db.SaveChangesAsync(ct);
        return estado;
    }

    public async Task<string> EditarTutorPendienteAsync(Guid uid, Guid jugador, EditarTutorPendienteRequest r, CancellationToken ct)
    {
        var org = await OrgDeJugadorAsync(jugador, ct);
        if (!await acceso.AdminOrgAsync(uid, org, ct)) throw NegocioException.Prohibido("Sin permiso para editar tutores de este jugador.");
        var actual = (r.EmailActual ?? "").Trim().ToLowerInvariant();
        var mail = (r.Tutor.Email ?? "").Trim().ToLowerInvariant();
        if (!EmailRx.IsMatch(mail)) throw NegocioException.Invalido("El email del tutor no es válido.");
        var rol = await db.Roles.FirstAsync(x => x.Codigo == "TUTOR", ct);
        var inv = await db.Invitaciones.FirstOrDefaultAsync(i => i.JugadorId == jugador && i.RolId == rol.Id && i.Email == actual && i.AplicadaEn == null, ct)
                  ?? throw NegocioException.Invalido("La invitación ya no está pendiente.");
        if (mail != actual && (await db.Invitaciones.AnyAsync(i => i.JugadorId == jugador && i.RolId == rol.Id && i.Email == mail && i.AplicadaEn == null, ct)
                               || await db.TutoresJugador.AnyAsync(x => x.JugadorId == jugador && x.Tutor.Email == mail, ct)))
            throw NegocioException.Conflicto("TUTOR_DUPLICADO", "Ese tutor ya está asociado al jugador.");
        inv.Email = mail; inv.Parentesco = Recorta(r.Tutor.Parentesco, 40); inv.NombreContacto = Recorta(r.Tutor.Nombre, 160); inv.TelefonoContacto = Recorta(r.Tutor.Telefono, 40);
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Email == mail, ct);
        if (u is not null) await AplicarTutorAsync(inv, u, rol.Id, ct);
        await db.SaveChangesAsync(ct);
        return u is null ? "pendiente" : "vinculado";
    }

    /// <summary>Envía el correo de invitación a cada madre, padre o tutor con invitación pendiente en la organización.</summary>
    public async Task<InvitacionesFamiliaResultado> EnviarInvitacionesAsync(Guid uid, Guid org, IReadOnlyList<string> emails, CancellationToken ct)
    {
        await acceso.ExigirAdminOrgAsync(uid, org, ct);
        var lista = emails.Select(e => e.Trim().ToLowerInvariant()).Where(e => e.Length > 0).Distinct().Take(10).ToList();
        if (lista.Count == 0) return new(true, []);
        var escuela = await db.Organizaciones.Where(o => o.Id == org).Select(o => o.Nombre).FirstAsync(ct);
        var pend = await db.Invitaciones.AsNoTracking()
            .Where(i => i.OrganizacionId == org && i.JugadorId != null && i.AplicadaEn == null && i.Rol.Codigo == "TUTOR" && lista.Contains(i.Email))
            .Select(i => new { i.Email, i.NombreContacto, Hijo = i.Jugador!.Nombre + " " + i.Jugador.Apellidos }).ToListAsync(ct);
        var fallidos = new List<string>();
        foreach (var g in pend.GroupBy(p => p.Email))
        {
            var nombre = g.Select(x => x.NombreContacto).FirstOrDefault(n => n is not null && n != g.Key);
            var ok = await notifier.EnviarAsync(g.Key, nombre, escuela, g.Select(x => x.Hijo.Trim()).Distinct().ToList(), ct);
            if (!ok) fallidos.Add(g.Key);
        }
        return new(fallidos.Count == 0, fallidos);
    }

    // ───────── Un tutor gestiona a sus hijos ─────────
    private Task<bool> EsTutorDeAsync(Guid uid, Guid jugador, CancellationToken ct) =>
        db.TutoresJugador.AnyAsync(t => t.JugadorId == jugador && t.TutorUsuarioId == uid, ct);

    private static string Igual(string? s) => (s ?? "").Trim().ToLowerInvariant();

    public async Task<Guid> AnadirHijoAsync(Guid uid, Guid org, HijoRequest r, CancellationToken ct)
    {
        if (!await acceso.TieneRolAsync(uid, org, ["TUTOR"], ct)) throw NegocioException.Prohibido("Solo los tutores de esta organización pueden añadir hijos.");
        var nombre = Recorta(r.Nombre, 120) ?? throw NegocioException.Invalido("El nombre es obligatorio.");
        var ape = Recorta(r.Apellidos, 120);
        if (r.FechaNacimiento > Hoy || r.FechaNacimiento < Hoy.AddYears(-100)) throw NegocioException.Invalido("Fecha de nacimiento no válida.");
        if (Mayor(r.FechaNacimiento)) throw NegocioException.Invalido("El jugador es mayor de edad y no necesita tutor.");
        if (await db.TutoresJugador.CountAsync(t => t.TutorUsuarioId == uid && t.Jugador.OrganizacionId == org, ct) >= 12)
            throw NegocioException.Invalido("Has alcanzado el máximo de hijos que se pueden añadir.");
        // Si la escuela ya dio de alta a ese alumno, no se duplica ni se enlaza sin permiso.
        var existentes = await db.Jugadores.Where(j => j.OrganizacionId == org && j.FechaNacimiento == r.FechaNacimiento).Select(j => new { j.Nombre, j.Apellidos }).ToListAsync(ct);
        if (existentes.Any(j => Igual(j.Nombre) == Igual(nombre) && Igual(j.Apellidos) == Igual(ape)))
            throw NegocioException.Conflicto("ALUMNO_EXISTE", "Ese alumno ya está dado de alta: pide a tu escuela que te asocie como tutor.");
        var j = new Jugador { Id = Guid.NewGuid(), OrganizacionId = org, Nombre = nombre, Apellidos = ape, FechaNacimiento = r.FechaNacimiento, CreatedAt = clock.GetUtcNow() };
        db.Jugadores.Add(j);
        db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = uid, JugadorId = j.Id, Parentesco = Recorta(r.Parentesco, 40) });
        await db.SaveChangesAsync(ct);
        return j.Id;
    }

    public async Task EditarHijoAsync(Guid uid, Guid jugador, HijoRequest r, CancellationToken ct)
    {
        if (!await EsTutorDeAsync(uid, jugador, ct)) throw NegocioException.Prohibido("Solo puedes editar las fichas de tus hijos.");
        var j = await db.Jugadores.FirstAsync(x => x.Id == jugador, ct);
        if (Mayor(j.FechaNacimiento)) throw NegocioException.Invalido("El jugador es mayor de edad.");
        var nombre = Recorta(r.Nombre, 120) ?? throw NegocioException.Invalido("El nombre es obligatorio.");
        var ape = Recorta(r.Apellidos, 120);
        if (r.FechaNacimiento > Hoy || Mayor(r.FechaNacimiento)) throw NegocioException.Invalido("Fecha de nacimiento no válida.");
        // La fecha decide la categoría: con el jugador ya en un equipo solo la cambia la escuela.
        if (j.FechaNacimiento is { } f && f != r.FechaNacimiento && await db.EquiposMiembros.AnyAsync(m => m.JugadorId == jugador, ct))
            throw NegocioException.Invalido("Ya está en un equipo: la fecha de nacimiento la cambia la escuela.");
        var otros = await db.Jugadores.Where(x => x.Id != jugador && x.OrganizacionId == j.OrganizacionId && x.FechaNacimiento == r.FechaNacimiento).Select(x => new { x.Nombre, x.Apellidos }).ToListAsync(ct);
        if (otros.Any(x => Igual(x.Nombre) == Igual(nombre) && Igual(x.Apellidos) == Igual(ape))) throw NegocioException.Conflicto("ALUMNO_EXISTE", "Ese alumno ya está dado de alta.");
        // Perfil deportivo: null = sin cambios, vacío = borrar.
        if (r.Genero is not null)
            j.Genero = string.IsNullOrWhiteSpace(r.Genero) ? null : CodigosParse.DeCodigo<GeneroTipo>(r.Genero) ?? throw NegocioException.Invalido("Género no válido.");
        if (r.ManoDominante is not null)
            j.ManoDominante = string.IsNullOrWhiteSpace(r.ManoDominante) ? null : CodigosParse.DeCodigo<ManoTipo>(r.ManoDominante) ?? throw NegocioException.Invalido("Mano dominante no válida.");
        if (r.Nivel is not null) j.Nivel = Recorta(r.Nivel, 60);
        j.Nombre = nombre; j.Apellidos = ape; j.FechaNacimiento = r.FechaNacimiento;
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Elimina la ficha de un hijo que nunca se ha usado.</summary>
    public async Task BorrarHijoAsync(Guid uid, Guid jugador, CancellationToken ct)
    {
        if (!await EsTutorDeAsync(uid, jugador, ct)) throw NegocioException.Prohibido("Solo puedes eliminar las fichas de tus hijos.");
        var j = await db.Jugadores.FirstAsync(x => x.Id == jugador, ct);
        if (j.UsuarioId is not null || Mayor(j.FechaNacimiento)
            || await db.EquiposMiembros.AnyAsync(m => m.JugadorId == jugador, ct)
            || await db.PartidosJugadores.AnyAsync(p => p.JugadorId == jugador, ct)
            || await db.TutoresJugador.AnyAsync(t => t.JugadorId == jugador && t.TutorUsuarioId != uid, ct)
            || await db.Invitaciones.AnyAsync(i => i.JugadorId == jugador && i.AplicadaEn == null, ct))
            throw NegocioException.Conflicto("FICHA_EN_USO", "Ficha en uso: pide a tu escuela que la elimine.");
        db.AceptacionesTextoLegal.RemoveRange(await db.AceptacionesTextoLegal.Where(a => a.JugadorId == jugador).ToListAsync(ct));
        db.Jugadores.Remove(j);
        await db.SaveChangesAsync(ct);
    }
}
