using System.Text.RegularExpressions;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Escuela;

/// <summary>Personas, equipos y usuarios de una organización (sustituye a las tablas/vistas/RPC de Supabase).</summary>
public sealed class EscuelaService(IAppDbContext db, Acceso acceso, TimeProvider clock, IInvitacionNotifier? invitaciones = null)
{
    private static readonly string[] Categorias = ["BENJAMIN", "ALEVIN", "INFANTIL", "CADETE", "JUNIOR", "ABSOLUTO", "VETERANOS"];
    private static readonly Regex EmailRx = new(@"^[^@\s]+@[^@\s]+\.[^@\s]+$", RegexOptions.Compiled);

    // ───────── Jugadores ─────────
    public async Task<List<JugadorDto>> JugadoresAsync(Guid uid, Guid org, CancellationToken ct)
    {
        await acceso.ExigirGestionaAsync(uid, org, ct);
        return await db.Jugadores.AsNoTracking().Where(j => j.OrganizacionId == org)
            .OrderBy(j => j.Apellidos).ThenBy(j => j.Nombre)
            .Select(j => new JugadorDto(j.Id, j.Nombre, j.Apellidos ?? "", j.FechaNacimiento)).ToListAsync(ct);
    }

    public async Task<JugadorDto> CrearJugadorAsync(Guid uid, Guid org, CrearJugadorRequest req, CancellationToken ct)
    {
        await acceso.ExigirAdminOrgAsync(uid, org, ct);
        var nombre = Texto(req.Nombre, 120, "El nombre es obligatorio.");
        var j = new Jugador
        {
            Id = Guid.NewGuid(), OrganizacionId = org, Nombre = nombre,
            Apellidos = req.Apellidos?.Trim() is { Length: > 0 } a ? a[..Math.Min(a.Length, 120)] : null,
            FechaNacimiento = req.FechaNacimiento, CreatedAt = clock.GetUtcNow(),
        };
        db.Jugadores.Add(j);
        await db.SaveChangesAsync(ct);
        return new JugadorDto(j.Id, j.Nombre, j.Apellidos ?? "", j.FechaNacimiento);
    }

    // ───────── Equipos ─────────
    public async Task<List<EquipoDto>> EquiposAsync(Guid uid, Guid org, CancellationToken ct)
    {
        if (!await acceso.EsAdminAsync(uid, ct) && !await acceso.EsMiembroAsync(uid, org, ct)) throw NegocioException.Prohibido();
        var filas = await db.Equipos.AsNoTracking().Where(e => e.OrganizacionId == org).OrderBy(e => e.Nombre).ToListAsync(ct);
        return filas.Select(Mapear).ToList();
    }

    public async Task<EquipoDto> CrearEquipoAsync(Guid uid, Guid org, CrearEquipoRequest req, CancellationToken ct)
    {
        await acceso.ExigirAdminOrgAsync(uid, org, ct);
        var nombre = Texto(req.Nombre, 120, "El nombre del equipo es obligatorio.");
        var deporte = Enum.TryParse<DeporteTipo>(req.Deporte, true, out var d) ? d : throw NegocioException.Invalido("Deporte no válido.");
        var cat = ValidarCategoria(req.Categoria);
        if (await db.Equipos.AnyAsync(e => e.OrganizacionId == org && e.Nombre == nombre, ct))
            throw NegocioException.Conflicto("EQUIPO_EXISTE", "Ya existe un equipo con ese nombre.");
        var e = new Equipo { Id = Guid.NewGuid(), OrganizacionId = org, Nombre = nombre, Deporte = deporte, Categoria = cat, CreatedAt = clock.GetUtcNow() };
        db.Equipos.Add(e);
        await db.SaveChangesAsync(ct);
        return Mapear(e);
    }

    /// <summary>La categoría solo se puede fijar una vez (equipos antiguos sin categoría).</summary>
    public async Task AsignarCategoriaAsync(Guid uid, Guid equipoId, string categoria, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        await acceso.ExigirAdminOrgAsync(uid, e.OrganizacionId, ct);
        if (e.Categoria is not null) return;
        e.Categoria = ValidarCategoria(categoria) ?? throw NegocioException.Invalido("Categoría no válida.");
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Cambia el nombre y, si se indica, la categoría (años de nacimiento admitidos). La categoría no cambia mientras el equipo esté inscrito en una liga.</summary>
    public async Task<EquipoDto> ActualizarEquipoAsync(Guid uid, Guid equipoId, ActualizarEquipoRequest req, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        await acceso.ExigirAdminOrgAsync(uid, e.OrganizacionId, ct);
        var nombre = Texto(req.Nombre, 120, "El nombre del equipo es obligatorio.");
        var cat = ValidarCategoria(req.Categoria);
        if (await db.Equipos.AnyAsync(x => x.OrganizacionId == e.OrganizacionId && x.Nombre == nombre && x.Id != equipoId, ct))
            throw NegocioException.Conflicto("EQUIPO_EXISTE", "Ya existe un equipo con ese nombre.");
        if (cat is not null && cat != e.Categoria)
        {
            if (await EstaEnLigaAsync(equipoId, ct))
                throw NegocioException.Conflicto("EQUIPO_EN_LIGA", "No se puede cambiar la categoría de un equipo inscrito en una liga.");
            e.Categoria = cat;
        }
        e.Nombre = nombre;
        await db.SaveChangesAsync(ct);
        return Mapear(e);
    }

    /// <summary>Solo se elimina un equipo que no esté inscrito en ninguna liga; se van con él su plantilla, entrenadores y entrenos.</summary>
    public async Task EliminarEquipoAsync(Guid uid, Guid equipoId, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        await acceso.ExigirAdminOrgAsync(uid, e.OrganizacionId, ct);
        if (await EstaEnLigaAsync(equipoId, ct))
            throw NegocioException.Conflicto("EQUIPO_EN_LIGA", "No se puede eliminar un equipo inscrito en una liga.");
        db.Convocatorias.RemoveRange(db.Convocatorias.Where(c => c.EquipoId == equipoId));
        db.EquiposMiembros.RemoveRange(db.EquiposMiembros.Where(m => m.EquipoId == equipoId));
        db.EntrenadoresEquipo.RemoveRange(db.EntrenadoresEquipo.Where(x => x.EquipoId == equipoId));
        db.Entrenos.RemoveRange(db.Entrenos.Where(x => x.EquipoId == equipoId));
        db.Equipos.Remove(e);
        await db.SaveChangesAsync(ct);
    }

    public async Task QuitarJugadorAsync(Guid uid, Guid equipoId, Guid jugadorId, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        await acceso.ExigirAdminOrgAsync(uid, e.OrganizacionId, ct);
        var m = await db.EquiposMiembros.FirstOrDefaultAsync(x => x.EquipoId == equipoId && x.JugadorId == jugadorId, ct)
                ?? throw NegocioException.NoEncontrado("El jugador no está en el equipo.");
        db.EquiposMiembros.Remove(m);
        await db.SaveChangesAsync(ct);
    }

    public async Task<List<UsuarioOrgDto>> EntrenadoresAsync(Guid uid, Guid equipoId, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        var ve = await acceso.EsAdminAsync(uid, ct) || await acceso.GestionaAsync(uid, e.OrganizacionId, ct)
                 || await acceso.EntrenaEquipoAsync(uid, equipoId, ct);
        if (!ve) throw NegocioException.Prohibido();
        var filas = await db.EntrenadoresEquipo.AsNoTracking().Where(x => x.EquipoId == equipoId)
            .Select(x => new { x.UsuarioId, x.Usuario.Email, x.Usuario.Nombre, x.Usuario.Apellidos }).ToListAsync(ct);
        return filas.Select(f => new UsuarioOrgDto(f.UsuarioId, f.Email, $"{f.Nombre} {f.Apellidos}".Trim(), "ENTRENADOR"))
            .OrderBy(u => u.Nombre).ThenBy(u => u.Email).ToList();
    }

    public async Task QuitarEntrenadorAsync(Guid uid, Guid equipoId, Guid usuarioId, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        await acceso.ExigirAdminOrgAsync(uid, e.OrganizacionId, ct);
        var x = await db.EntrenadoresEquipo.FirstOrDefaultAsync(a => a.EquipoId == equipoId && a.UsuarioId == usuarioId, ct)
                ?? throw NegocioException.NoEncontrado("El entrenador no está asignado al equipo.");
        db.EntrenadoresEquipo.Remove(x);
        await db.SaveChangesAsync(ct);
    }

    public async Task<List<MiembroDto>> PlantillaAsync(Guid uid, Guid equipoId, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        var ve = await acceso.EsAdminAsync(uid, ct) || await acceso.GestionaAsync(uid, e.OrganizacionId, ct)
                 || await acceso.EntrenaEquipoAsync(uid, equipoId, ct) || await acceso.ParticipaEnEquipoAsync(uid, equipoId, ct);
        if (!ve) throw NegocioException.Prohibido();
        return await db.EquiposMiembros.AsNoTracking().Where(m => m.EquipoId == equipoId)
            .OrderBy(m => m.Jugador.Nombre)
            .Select(m => new MiembroDto(m.JugadorId, m.Jugador.Nombre, m.Jugador.Apellidos ?? "")).ToListAsync(ct);
    }

    public async Task AnadirJugadorAsync(Guid uid, Guid equipoId, Guid jugadorId, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        await acceso.ExigirAdminOrgAsync(uid, e.OrganizacionId, ct);
        var orgJugador = await db.Jugadores.Where(j => j.Id == jugadorId).Select(j => (Guid?)j.OrganizacionId).FirstOrDefaultAsync(ct)
                         ?? throw NegocioException.NoEncontrado("Jugador no encontrado.");
        if (orgJugador != e.OrganizacionId) throw NegocioException.Invalido("El jugador no pertenece a la organización del equipo.");
        if (await db.EquiposMiembros.AnyAsync(m => m.EquipoId == equipoId && m.JugadorId == jugadorId, ct))
            throw NegocioException.Conflicto("YA_EN_EQUIPO", "El jugador ya está en el equipo.");
        db.EquiposMiembros.Add(new EquipoMiembro { EquipoId = equipoId, JugadorId = jugadorId, FechaAlta = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime) });
        await db.SaveChangesAsync(ct);
    }

    public async Task AsignarEntrenadorAsync(Guid uid, Guid equipoId, Guid usuarioId, CancellationToken ct)
    {
        var e = await CargarEquipoAsync(equipoId, ct);
        await acceso.ExigirAdminOrgAsync(uid, e.OrganizacionId, ct);
        if (!await acceso.TieneRolAsync(usuarioId, e.OrganizacionId, ["ENTRENADOR"], ct))
            throw NegocioException.Invalido("El usuario no es entrenador de esta organización.");
        if (await db.EntrenadoresEquipo.AnyAsync(x => x.EquipoId == equipoId && x.UsuarioId == usuarioId, ct))
            throw NegocioException.Conflicto("YA_ENTRENA", "El entrenador ya está asignado al equipo.");
        db.EntrenadoresEquipo.Add(new EntrenadorEquipo { EquipoId = equipoId, UsuarioId = usuarioId });
        await db.SaveChangesAsync(ct);
    }

    // ───────── Usuarios e invitaciones ─────────
    public async Task<List<UsuarioOrgDto>> UsuariosAsync(Guid uid, Guid org, CancellationToken ct)
    {
        await acceso.ExigirAdminOrgAsync(uid, org, ct);
        var filas = await db.AsignacionesRol.AsNoTracking().Where(a => a.OrganizacionId == org)
            .Select(a => new { a.UsuarioId, a.Usuario.Email, a.Usuario.Nombre, a.Usuario.Apellidos, Rol = a.Rol.Codigo }).ToListAsync(ct);
        return filas.Select(f => new UsuarioOrgDto(f.UsuarioId, f.Email, $"{f.Nombre} {f.Apellidos}".Trim(), f.Rol)).ToList();
    }

    public async Task<bool> TieneInvitacionEntrenadorAsync(Guid uid, Guid org, CancellationToken ct)
    {
        await acceso.ExigirAdminOrgAsync(uid, org, ct);
        return await db.Invitaciones.AnyAsync(i => i.OrganizacionId == org && i.Rol.Codigo == "ENTRENADOR", ct);
    }

    internal static string DescribirRol(string codigo) => codigo switch
    {
        "ADMIN_ESCUELAS" => "administrador/a de la escuela",
        "ORGANIZADOR_LIGAS" => "organizador/a de ligas",
        "ENTRENADOR" => "entrenador/a",
        "JUGADOR" => "jugador/a",
        "TUTOR" => "madre, padre o tutor/a",
        _ => "miembro",
    };

    public async Task<Guid> InvitarAsync(Guid uid, Guid org, InvitarRequest req, CancellationToken ct)
    {
        var rolCodigo = (req.Rol ?? "").Trim().ToUpperInvariant();
        // El administrador de la escuela invita a todo; quien gestiona ligas solo a otros organizadores.
        if (!(await acceso.AdminOrgAsync(uid, org, ct) || (rolCodigo == "ORGANIZADOR_LIGAS" && await acceso.GestionaAsync(uid, org, ct))))
            throw NegocioException.Prohibido("Sin permiso para invitar.");
        if (rolCodigo == "ADMINISTRADOR") throw NegocioException.Invalido("Rol no invitable.");
        var mail = (req.Email ?? "").Trim().ToLowerInvariant();
        if (!EmailRx.IsMatch(mail) || mail.Length > 254) throw NegocioException.Invalido("El correo no es válido.");
        var rol = await db.Roles.FirstOrDefaultAsync(r => r.Codigo == rolCodigo, ct) ?? throw NegocioException.Invalido("Rol desconocido.");
        if (req.JugadorId is { } jid)
        {
            var orgJ = await db.Jugadores.Where(j => j.Id == jid).Select(j => j.OrganizacionId).FirstOrDefaultAsync(ct);
            if (orgJ != org) throw NegocioException.Invalido("El jugador no pertenece a la organización.");
        }
        if (rolCodigo == "TUTOR" && req.JugadorId is { } hijo)
            await Familia.FamiliaService.ExigirHuecoTutorAsync(db, hijo, mail, ct);
        var ahora = clock.GetUtcNow();
        var inv = new Invitacion { Id = Guid.NewGuid(), OrganizacionId = org, Email = mail, RolId = rol.Id, JugadorId = req.JugadorId, CreatedAt = ahora, CaducaEn = ahora.AddDays(30) };
        db.Invitaciones.Add(inv);

        // Si el correo ya tiene cuenta, la invitación se aplica al momento.
        var usuarioId = await db.Usuarios.Where(u => u.Email == mail).Select(u => (Guid?)u.Id).FirstOrDefaultAsync(ct);
        if (usuarioId is { } u)
        {
            if (!await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == u && a.RolId == rol.Id && a.OrganizacionId == org && a.CompeticionId == null, ct))
                db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = rol.Id, OrganizacionId = org, CreatedAt = ahora });
            if (req.JugadorId is { } j)
            {
                if (rolCodigo == "TUTOR" && !await db.TutoresJugador.AnyAsync(t => t.TutorUsuarioId == u && t.JugadorId == j, ct))
                    db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = u, JugadorId = j });
                else if (rolCodigo == "JUGADOR")
                {
                    var ficha = await db.Jugadores.FirstOrDefaultAsync(x => x.Id == j && x.UsuarioId == null, ct);
                    if (ficha is not null) ficha.UsuarioId = u;
                }
            }
            inv.AplicadaEn = ahora;
        }
        await db.SaveChangesAsync(ct);
        // Sin cuenta todavía: el correo de invitación lleva el enlace con el token con el que podrá darse de alta.
        if (usuarioId is null && invitaciones is not null)
        {
            var escuela = await db.Organizaciones.Where(o => o.Id == org).Select(o => o.Nombre).FirstAsync(ct);
            await invitaciones.EnviarAsync(mail, escuela, DescribirRol(rolCodigo), ct);
        }
        return inv.Id;
    }

    // ───────── helpers ─────────
    private async Task<Equipo> CargarEquipoAsync(Guid id, CancellationToken ct) =>
        await db.Equipos.FirstOrDefaultAsync(e => e.Id == id, ct) ?? throw NegocioException.NoEncontrado("Equipo no encontrado.");

    /// <summary>¿Tiene el equipo alguna inscripción (en cualquier estado) en una liga?</summary>
    private Task<bool> EstaEnLigaAsync(Guid equipoId, CancellationToken ct) => db.Inscripciones.AnyAsync(i => i.EquipoId == equipoId, ct);

    private static EquipoDto Mapear(Equipo e) => new(e.Id, e.Nombre, e.Deporte.ToCodigo(), e.Categoria);

    private static string? ValidarCategoria(string? c)
    {
        if (string.IsNullOrWhiteSpace(c)) return null;
        var v = c.Trim().ToUpperInvariant();
        return Categorias.Contains(v) ? v : throw NegocioException.Invalido("Categoría no válida.");
    }

    private static string Texto(string? s, int max, string vacio)
    {
        var t = s?.Trim();
        if (string.IsNullOrEmpty(t)) throw NegocioException.Invalido(vacio);
        return t.Length > max ? t[..max] : t;
    }
}
