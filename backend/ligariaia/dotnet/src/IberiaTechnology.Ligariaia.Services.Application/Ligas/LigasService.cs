using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Ligas;

/// <summary>Ligas (competiciones): alta y configuración, categorías, inscripciones, invitaciones y organizadores.</summary>
public sealed class LigasService(IAppDbContext db, Acceso acceso, TimeProvider clock, Notificaciones.Notificador? avisos = null, IInvitacionNotifier? invitaciones = null)
{
    private static readonly string[] Categorias = ["BENJAMIN", "ALEVIN", "INFANTIL", "CADETE", "JUNIOR", "ABSOLUTO", "VETERANOS"];
    private static readonly string[] Desempates = ["ENFRENTAMIENTO", "DIF_PARTIDOS", "DIF_SETS", "DIF_JUEGOS"];
    private static readonly System.Text.RegularExpressions.Regex EmailRx = new(@"^[^@\s]+@[^@\s]+\.[^@\s]+$");

    // ───────── Visibilidad y gobierno (app.ve_competicion / app.gestiona_comp) ─────────
    private IQueryable<Competicion> Visibles(Guid uid, bool admin) =>
        db.Competiciones.Where(c => admin || c.OrganizadorId == uid
            || db.AsignacionesRol.Any(a => a.UsuarioId == uid && a.OrganizacionId == c.OrganizacionId)
            || db.AsignacionesRol.Any(a => a.UsuarioId == uid && a.CompeticionId == c.Id && a.Rol.Codigo == "ORGANIZADOR_LIGAS")
            || db.CompeticionesOrg.Any(co => co.CompeticionId == c.Id && co.EstadoInvitacion == InvitacionEstado.Aceptada
                   && db.AsignacionesRol.Any(a => a.UsuarioId == uid && a.OrganizacionId == co.OrganizacionId))
            || db.Inscripciones.Any(i => i.Categoria.CompeticionId == c.Id
                   && db.AsignacionesRol.Any(a => a.UsuarioId == uid && a.OrganizacionId == i.Equipo.OrganizacionId)));

    public async Task<bool> VeAsync(Guid uid, Guid comp, CancellationToken ct) =>
        await Visibles(uid, await acceso.EsAdminAsync(uid, ct)).AnyAsync(c => c.Id == comp, ct);

    public async Task<bool> GestionaCompAsync(Guid uid, Competicion c, CancellationToken ct) =>
        c.OrganizadorId == uid || await acceso.GestionaAsync(uid, c.OrganizacionId, ct)
        || await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == uid && a.CompeticionId == c.Id && a.Rol.Codigo == "ORGANIZADOR_LIGAS", ct);

    private async Task<Competicion> CargarAsync(Guid id, CancellationToken ct) =>
        await db.Competiciones.FirstOrDefaultAsync(c => c.Id == id, ct) ?? throw NegocioException.NoEncontrado("Competición no encontrada.");

    private async Task<Competicion> GestionadaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var c = await CargarAsync(id, ct);
        if (!await GestionaCompAsync(uid, c, ct)) throw NegocioException.Prohibido("Sin permiso para gestionar esta liga.");
        return c;
    }

    private static void ExigirAbierta(Competicion c)
    {
        if (c.Estado is CompeticionEstado.Finalizada or CompeticionEstado.Cancelada)
            throw NegocioException.Invalido("La competición ya no admite cambios.");
    }

    // ───────── Ligas ─────────
    public async Task<List<LigaDto>> MisLigasAsync(Guid uid, Guid? org, CancellationToken ct)
    {
        var q = Visibles(uid, await acceso.EsAdminAsync(uid, ct));
        if (org is { } o) q = q.Where(c => c.OrganizacionId == o);
        var filas = await q.AsNoTracking().OrderBy(c => c.CreatedAt).ToListAsync(ct);
        return filas.Select(Mapear).ToList();
    }

    public async Task<List<LigaAbiertaDto>> LigasAbiertasAsync(Guid uid, CancellationToken ct)
    {
        var admin = await acceso.EsAdminAsync(uid, ct);
        // Solo para quien administra una escuela (o el superadministrador).
        if (!admin && !await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMIN_ESCUELAS", ct)) return [];
        var filas = await db.Competiciones.AsNoTracking().Where(c => c.Estado == CompeticionEstado.InscripcionAbierta
                && (((c.Tipo == CompeticionTipo.Municipal || c.Tipo == CompeticionTipo.EntreEscuelas)
                      && (c.Visibilidad == CompeticionVisibilidad.Publica || db.CompeticionesOrg.Any(co => co.CompeticionId == c.Id && co.Invitada
                            && co.EstadoInvitacion == InvitacionEstado.Aceptada
                            && db.AsignacionesRol.Any(a => a.UsuarioId == uid && a.OrganizacionId == co.OrganizacionId && a.Rol.Codigo == "ADMIN_ESCUELAS"))))
                    || admin || db.AsignacionesRol.Any(a => a.UsuarioId == uid && a.OrganizacionId == c.OrganizacionId)))
            .Select(c => new { c.Id, c.Nombre, c.Deporte, Org = c.Organizacion.Nombre, c.Visibilidad, c.CategoriaEquipo }).ToListAsync(ct);
        return filas.Select(f => new LigaAbiertaDto(f.Id, f.Nombre, f.Deporte.ToCodigo(), NombreDeporte(f.Deporte), f.Org, f.Visibilidad.ToCodigo(), f.CategoriaEquipo)).ToList();
    }

    public async Task<Guid> CrearLigaAsync(Guid uid, Guid org, CrearLigaRequest r, CancellationToken ct)
    {
        await acceso.ExigirGestionaAsync(uid, org, ct);
        var nombre = r.Nombre?.Trim();
        if (string.IsNullOrEmpty(nombre)) throw NegocioException.Invalido("Falta el nombre de la competición.");
        var deporte = CodigosParse.DeCodigo<DeporteTipo>(r.Deporte) ?? throw NegocioException.Invalido("Deporte no válido.");
        var tipo = CodigosParse.DeCodigo<CompeticionTipo>(r.Tipo) ?? throw NegocioException.Invalido("Tipo de competición no válido.");
        var vis = CodigosParse.DeCodigo<CompeticionVisibilidad>(r.Visibilidad ?? "PUBLICA") ?? throw NegocioException.Invalido("Visibilidad no válida.");
        var formato = CodigosParse.DeCodigo<CompeticionFormato>(r.Formato ?? "LIGA") ?? throw NegocioException.Invalido("Formato no válido.");
        if (r.FechaInicio is { } fi && r.FechaFin is { } ff && ff < fi) throw NegocioException.Invalido("La fecha de fin es anterior a la de inicio.");
        var ahora = clock.GetUtcNow();
        var c = new Competicion
        {
            Id = Guid.NewGuid(), OrganizacionId = org, OrganizadorId = uid, Nombre = nombre[..Math.Min(nombre.Length, 160)],
            Tipo = tipo, Deporte = deporte, Formato = formato, Visibilidad = vis, FechaInicio = r.FechaInicio, FechaFin = r.FechaFin,
            PuntosVictoria = (short)(r.PuntosVictoria ?? 3), PuntosEmpate = (short)(r.PuntosEmpate ?? 1), PuntosDerrota = (short)(r.PuntosDerrota ?? 0),
            CategoriaEquipo = ValidarCategoria(r.CategoriaEquipo), CreatedAt = ahora, UpdatedAt = ahora,
        };
        if (r.JuegosPorSet is not null || r.SetsPorPartido is not null) AplicarMarcador(c, r.JuegosPorSet, r.SetsPorPartido, r.SuperTiebreak ?? false);
        db.Competiciones.Add(c);
        db.Categorias.Add(new Categoria { Id = Guid.NewGuid(), CompeticionId = c.Id, Nombre = "General" });
        db.CompeticionesOrg.Add(new CompeticionOrg { CompeticionId = c.Id, OrganizacionId = org, EstadoInvitacion = InvitacionEstado.Aceptada });
        await db.SaveChangesAsync(ct);
        return c.Id;
    }

    /// <summary>Solo en borrador se editan nombre y fechas.</summary>
    public async Task EditarAsync(Guid uid, Guid id, EditarLigaRequest r, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, id, ct);
        if (c.Estado != CompeticionEstado.Borrador) return;
        var nombre = r.Nombre?.Trim();
        if (string.IsNullOrEmpty(nombre)) throw NegocioException.Invalido("Falta el nombre de la competición.");
        if (r.FechaInicio is { } fi && r.FechaFin is { } ff && ff < fi) throw NegocioException.Invalido("La fecha de fin es anterior a la de inicio.");
        c.Nombre = nombre; c.FechaInicio = r.FechaInicio; c.FechaFin = r.FechaFin; c.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    public async Task PublicarAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, id, ct);
        if (c.Estado != CompeticionEstado.Borrador) return;
        c.Estado = CompeticionEstado.InscripcionAbierta; c.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    public async Task ConfigurarCategoriaAsync(Guid uid, Guid id, string categoria, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, id, ct);
        if (c.Estado != CompeticionEstado.Borrador) return;
        var cat = ValidarCategoria(categoria) ?? throw NegocioException.Invalido("Categoría no válida.");
        // No puede dejar dentro equipos de otra categoría.
        if (await db.Inscripciones.AnyAsync(i => i.Categoria.CompeticionId == id && i.Equipo.Categoria != cat, ct))
            throw NegocioException.Invalido("La categoría del equipo no coincide con la de la liga.");
        c.CategoriaEquipo = cat; c.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    public async Task ConfigurarMarcadorAsync(Guid uid, Guid id, MarcadorRequest r, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, id, ct);
        if (await db.SetsPartido.AnyAsync(s => s.Partido.Encuentro.Jornada.Categoria.CompeticionId == id, ct))
            throw NegocioException.Invalido("Ya hay resultados registrados; no se pueden cambiar las reglas.");
        AplicarMarcador(c, r.Juegos, r.Sets, r.SuperTiebreak);
        c.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    public async Task ConfigurarPuntuacionAsync(Guid uid, Guid id, PuntuacionRequest r, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, id, ct);
        if (c.Estado != CompeticionEstado.Borrador) return;
        c.PuntosVictoria = (short)r.Victoria; c.PuntosEmpate = (short)r.Empate; c.PuntosDerrota = (short)r.Derrota;
        c.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    public async Task FijarDesempateAsync(Guid uid, Guid id, List<string> criterios, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, id, ct);
        var lista = (criterios ?? []).Select(x => x.Trim().ToUpperInvariant()).ToList();
        if (lista.Count is < 1 or > 4) throw NegocioException.Invalido("Indica entre 1 y 4 criterios de desempate.");
        if (lista.Any(x => !Desempates.Contains(x))) throw NegocioException.Invalido("Criterio de desempate no válido.");
        if (lista.Distinct().Count() != lista.Count) throw NegocioException.Invalido("Los criterios de desempate no pueden repetirse.");
        c.Desempate = string.Join(',', lista); c.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    // ───────── Categorías internas de la liga ─────────
    public async Task<List<CategoriaLigaDto>> CategoriasAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        // Las ve quien ve la liga o quien puede inscribirse en ella (liga abierta).
        if (!await VeAsync(uid, comp, ct) && !(await LigasAbiertasAsync(uid, ct)).Any(l => l.CompeticionId == comp)) throw NegocioException.Prohibido();
        var f = await db.Categorias.AsNoTracking().Where(x => x.CompeticionId == comp).OrderBy(x => x.Nombre).ToListAsync(ct);
        return f.Select(x => new CategoriaLigaDto(x.CompeticionId, x.Id, x.Nombre, x.Genero?.ToCodigo(), x.EdadMin, x.EdadMax, x.Nivel)).ToList();
    }

    public async Task<Guid> CrearCategoriaAsync(Guid uid, Guid comp, CrearCategoriaRequest r, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, comp, ct);
        ExigirAbierta(c);
        var nombre = r.Nombre?.Trim();
        if (string.IsNullOrEmpty(nombre)) throw NegocioException.Invalido("Falta el nombre de la categoría.");
        GeneroTipo? genero = r.Genero is null ? null : CodigosParse.DeCodigo<GeneroTipo>(r.Genero) ?? throw NegocioException.Invalido("Género no válido.");
        var cat = new Categoria
        {
            Id = Guid.NewGuid(), CompeticionId = comp, Nombre = nombre, Genero = genero,
            EdadMin = (short?)r.EdadMin, EdadMax = (short?)r.EdadMax, Nivel = string.IsNullOrWhiteSpace(r.Nivel) ? null : r.Nivel.Trim(),
        };
        db.Categorias.Add(cat);
        await db.SaveChangesAsync(ct);
        return cat.Id;
    }

    /// <summary>Solo se elimina una categoría vacía y nunca la última de la liga.</summary>
    public async Task EliminarCategoriaAsync(Guid uid, Guid categoriaId, CancellationToken ct)
    {
        var ca = await db.Categorias.FirstOrDefaultAsync(x => x.Id == categoriaId, ct) ?? throw NegocioException.NoEncontrado("Categoría no encontrada.");
        await GestionadaAsync(uid, ca.CompeticionId, ct);
        if (await db.Inscripciones.AnyAsync(i => i.CategoriaId == ca.Id, ct)) throw NegocioException.Invalido("La categoría tiene equipos inscritos.");
        if (await db.Categorias.CountAsync(x => x.CompeticionId == ca.CompeticionId, ct) <= 1) throw NegocioException.Invalido("La liga necesita al menos una categoría.");
        db.Categorias.Remove(ca);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Inscripciones ─────────
    public async Task<string> InscribirAsync(Guid uid, Guid comp, InscribirRequest r, CancellationToken ct)
    {
        var c = await CargarAsync(comp, ct);
        var e = await db.Equipos.FirstOrDefaultAsync(x => x.Id == r.EquipoId, ct) ?? throw NegocioException.NoEncontrado("Equipo no encontrado.");
        var gestiona = await GestionaCompAsync(uid, c, ct);
        if (!(gestiona || await acceso.AdminOrgAsync(uid, e.OrganizacionId, ct))) throw NegocioException.Prohibido("Sin permiso para inscribir este equipo.");
        if (c.Estado != CompeticionEstado.InscripcionAbierta) throw NegocioException.Invalido("La competición no está abierta a inscripción.");

        var invitada = await db.CompeticionesOrg.AnyAsync(co => co.CompeticionId == c.Id && co.OrganizacionId == e.OrganizacionId
                                                              && co.Invitada && co.EstadoInvitacion == InvitacionEstado.Aceptada, ct);
        var abiertaAFuera = c.Tipo is CompeticionTipo.Municipal or CompeticionTipo.EntreEscuelas && (c.Visibilidad == CompeticionVisibilidad.Publica || invitada);
        if (!(e.OrganizacionId == c.OrganizacionId || abiertaAFuera))
            throw NegocioException.Prohibido("La competición es privada: solo participan las escuelas invitadas.");
        var estado = gestiona || e.OrganizacionId == c.OrganizacionId || invitada ? InscripcionEstado.Aceptada : InscripcionEstado.Pendiente;

        Guid catId;
        if (r.CategoriaId is { } pc)
        {
            catId = await db.Categorias.Where(x => x.Id == pc && x.CompeticionId == c.Id).Select(x => x.Id).FirstOrDefaultAsync(ct);
            if (catId == Guid.Empty) throw NegocioException.Invalido("La categoría no pertenece a la competición.");
        }
        else
        {
            var cats = await db.Categorias.Where(x => x.CompeticionId == c.Id).Select(x => x.Id).ToListAsync(ct);
            if (cats.Count > 1) throw NegocioException.Invalido("Elige una categoría.");
            catId = cats.Single();
        }
        // Reglas de los disparadores validar_inscripcion y check_categoria_inscripcion.
        if (c.Deporte != e.Deporte) throw NegocioException.Invalido("El deporte del equipo no coincide con la competición.");
        if (await db.Jornadas.AnyAsync(j => j.CategoriaId == catId, ct)) throw NegocioException.Invalido("El calendario ya está generado; no se admiten más inscripciones.");
        if (c.CategoriaEquipo is not null && e.Categoria != c.CategoriaEquipo) throw NegocioException.Invalido("La categoría del equipo no coincide con la de la liga.");
        if (await db.Inscripciones.AnyAsync(i => i.CategoriaId == catId && i.EquipoId == e.Id, ct))
            throw NegocioException.Conflicto("YA_INSCRITO", "El equipo ya está inscrito en esta categoría.");

        db.Inscripciones.Add(new Inscripcion { Id = Guid.NewGuid(), CategoriaId = catId, EquipoId = e.Id, Estado = estado, Fecha = clock.GetUtcNow() });
        if (!await db.CompeticionesOrg.AnyAsync(co => co.CompeticionId == c.Id && co.OrganizacionId == e.OrganizacionId, ct))
            db.CompeticionesOrg.Add(new CompeticionOrg { CompeticionId = c.Id, OrganizacionId = e.OrganizacionId, EstadoInvitacion = estado == InscripcionEstado.Aceptada ? InvitacionEstado.Aceptada : InvitacionEstado.Pendiente });
        await db.SaveChangesAsync(ct);
        return estado.ToCodigo().ToLowerInvariant();
    }

    public async Task<List<InscripcionDto>> InscripcionesLigaAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        var c = await CargarAsync(comp, ct);
        var gestiona = await GestionaCompAsync(uid, c, ct);
        var f = await DatosInscripcion(db.Inscripciones.Where(i => i.Categoria.CompeticionId == comp)).ToListAsync(ct);
        if (!gestiona)
        {
            var mias = await db.AsignacionesRol.Where(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMIN_ESCUELAS" && a.OrganizacionId != null).Select(a => a.OrganizacionId!.Value).ToListAsync(ct);
            f = f.Where(x => mias.Contains(x.OrganizacionId)).ToList();
        }
        return f.OrderBy(x => x.Fecha).ToList();
    }

    public async Task<List<InscripcionDto>> InscripcionesEscuelaAsync(Guid uid, Guid org, CancellationToken ct)
    {
        if (!await acceso.EsAdminAsync(uid, ct) && !await acceso.EsMiembroAsync(uid, org, ct)) throw NegocioException.Prohibido();
        return (await DatosInscripcion(db.Inscripciones.Where(i => i.Equipo.OrganizacionId == org)).ToListAsync(ct)).OrderBy(x => x.Fecha).ToList();
    }

    public async Task<bool> TieneInscripcionesAsync(Guid uid, Guid org, CancellationToken ct)
    {
        if (!await acceso.EsAdminAsync(uid, ct) && !await acceso.EsMiembroAsync(uid, org, ct)) throw NegocioException.Prohibido();
        return await db.Inscripciones.AnyAsync(i => i.Equipo.OrganizacionId == org, ct);
    }

    public async Task ResolverInscripcionAsync(Guid uid, Guid inscripcionId, bool aceptar, CancellationToken ct)
    {
        var i = await db.Inscripciones.Include(x => x.Categoria).Include(x => x.Equipo).FirstOrDefaultAsync(x => x.Id == inscripcionId, ct)
                ?? throw NegocioException.NoEncontrado("Inscripción no encontrada.");
        var c = await GestionadaAsync(uid, i.Categoria.CompeticionId, ct);
        if (i.Estado != InscripcionEstado.Pendiente) throw NegocioException.Invalido("La inscripción ya está resuelta.");
        if (aceptar && await db.Jornadas.AnyAsync(j => j.CategoriaId == i.CategoriaId, ct))
            throw NegocioException.Invalido("El calendario ya está generado; no se admiten más inscripciones.");
        i.Estado = aceptar ? InscripcionEstado.Aceptada : InscripcionEstado.Rechazada;
        if (aceptar)
        {
            var co = await db.CompeticionesOrg.FirstOrDefaultAsync(x => x.CompeticionId == c.Id && x.OrganizacionId == i.Equipo.OrganizacionId, ct);
            if (co is null) db.CompeticionesOrg.Add(new CompeticionOrg { CompeticionId = c.Id, OrganizacionId = i.Equipo.OrganizacionId, EstadoInvitacion = InvitacionEstado.Aceptada });
            else co.EstadoInvitacion = InvitacionEstado.Aceptada;
        }
        if (avisos is not null)
            await avisos.AvisarEquiposAsync([i.EquipoId], Notificaciones.Notificador.Tipos.Inscripcion, aceptar ? "Inscripción aceptada" : "Inscripción rechazada",
                $"Tu inscripción en «{c.Nombre}» ha sido {(aceptar ? "aceptada" : "rechazada")}.",
                new Dictionary<string, object?> { ["ruta"] = "inscripcion", ["inscripcion_id"] = i.Id }, uid, ct);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Invitaciones de escuelas a una liga ─────────
    public async Task<List<EscuelaInvitableDto>> EscuelasInvitablesAsync(Guid uid, CancellationToken ct)
    {
        var puede = await acceso.EsAdminAsync(uid, ct)
                    || await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == uid && (a.Rol.Codigo == "ADMIN_ESCUELAS" || a.Rol.Codigo == "ORGANIZADOR_LIGAS"), ct);
        if (!puede) return [];
        return await db.Organizaciones.AsNoTracking().Where(o => o.Tipo == OrganizacionTipo.Escuela && o.Activa)
            .OrderBy(o => o.Nombre).Select(o => new EscuelaInvitableDto(o.Id, o.Nombre, o.Ciudad)).ToListAsync(ct);
    }

    public async Task<List<InvitacionLigaDto>> InvitacionesLigaAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        await GestionadaAsync(uid, comp, ct);
        var f = await db.CompeticionesOrg.AsNoTracking().Where(co => co.CompeticionId == comp && co.Invitada)
            .OrderBy(co => co.Organizacion.Nombre)
            .Select(co => new { co.CompeticionId, co.OrganizacionId, co.Organizacion.Nombre, co.Organizacion.Ciudad, co.EstadoInvitacion }).ToListAsync(ct);
        return f.Select(x => new InvitacionLigaDto(x.CompeticionId, x.OrganizacionId, x.Nombre, x.Ciudad, x.EstadoInvitacion.ToCodigo().ToLowerInvariant())).ToList();
    }

    public async Task InvitarEscuelaAsync(Guid uid, Guid comp, Guid orgId, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, comp, ct);
        if (c.Tipo is not (CompeticionTipo.Municipal or CompeticionTipo.EntreEscuelas)) throw NegocioException.Invalido("Esta competición no admite escuelas de fuera.");
        ExigirAbierta(c);
        var o = await db.Organizaciones.FirstOrDefaultAsync(x => x.Id == orgId, ct);
        if (o is null || o.Tipo != OrganizacionTipo.Escuela || !o.Activa) throw NegocioException.Invalido("Solo se puede invitar a escuelas activas.");
        var prev = await db.CompeticionesOrg.FirstOrDefaultAsync(x => x.CompeticionId == comp && x.OrganizacionId == orgId, ct);
        if (prev is not null)
        {
            if (prev.Invitada && prev.EstadoInvitacion == InvitacionEstado.Rechazada) { prev.EstadoInvitacion = InvitacionEstado.Pendiente; await db.SaveChangesAsync(ct); return; }
            throw NegocioException.Conflicto("YA_PARTICIPA", "La escuela ya participa, está invitada o tiene una solicitud.");
        }
        db.CompeticionesOrg.Add(new CompeticionOrg { CompeticionId = comp, OrganizacionId = orgId, EstadoInvitacion = InvitacionEstado.Pendiente, Invitada = true });
        await db.SaveChangesAsync(ct);
    }

    public async Task RetirarInvitacionAsync(Guid uid, Guid comp, Guid orgId, CancellationToken ct)
    {
        await GestionadaAsync(uid, comp, ct);
        var co = await db.CompeticionesOrg.FirstOrDefaultAsync(x => x.CompeticionId == comp && x.OrganizacionId == orgId && x.Invitada, ct)
                 ?? throw NegocioException.Invalido("Invitación no encontrada.");
        if (await db.Inscripciones.AnyAsync(i => i.Categoria.CompeticionId == comp && i.Equipo.OrganizacionId == orgId, ct))
            throw NegocioException.Invalido("La escuela ya tiene equipos inscritos.");
        db.CompeticionesOrg.Remove(co);
        await db.SaveChangesAsync(ct);
    }

    public async Task<List<MiInvitacionDto>> MisInvitacionesAsync(Guid uid, CancellationToken ct)
    {
        var admin = await acceso.EsAdminAsync(uid, ct);
        var f = await db.CompeticionesOrg.AsNoTracking().Where(co => co.Invitada && co.EstadoInvitacion == InvitacionEstado.Pendiente
                && co.Competicion.Estado != CompeticionEstado.Finalizada && co.Competicion.Estado != CompeticionEstado.Cancelada
                && (admin || db.AsignacionesRol.Any(a => a.UsuarioId == uid && a.OrganizacionId == co.OrganizacionId && a.Rol.Codigo == "ADMIN_ESCUELAS")))
            .OrderBy(co => co.Competicion.Nombre)
            .Select(co => new { co.CompeticionId, co.OrganizacionId, Escuela = co.Organizacion.Nombre, co.Competicion.Nombre, co.Competicion.Deporte, Organizadora = co.Competicion.Organizacion.Nombre })
            .ToListAsync(ct);
        return f.Select(x => new MiInvitacionDto(x.CompeticionId, x.OrganizacionId, x.Escuela, x.Nombre, x.Deporte.ToCodigo(), NombreDeporte(x.Deporte), x.Organizadora)).ToList();
    }

    public async Task ResponderInvitacionAsync(Guid uid, Guid comp, Guid orgId, bool aceptar, CancellationToken ct)
    {
        await acceso.ExigirAdminOrgAsync(uid, orgId, ct);
        var co = await db.CompeticionesOrg.FirstOrDefaultAsync(x => x.CompeticionId == comp && x.OrganizacionId == orgId && x.Invitada, ct)
                 ?? throw NegocioException.Invalido("Invitación no encontrada.");
        if (co.EstadoInvitacion != InvitacionEstado.Pendiente) throw NegocioException.Invalido("La invitación ya está resuelta.");
        co.EstadoInvitacion = aceptar ? InvitacionEstado.Aceptada : InvitacionEstado.Rechazada;
        await db.SaveChangesAsync(ct);
    }

    // ───────── Organizadores ─────────
    /// <summary>Quienes organizan ligas de la organización (los ve quien la gestiona).</summary>
    public async Task<List<UsuarioOrganizadorDto>> OrganizadoresOrgAsync(Guid uid, Guid org, CancellationToken ct)
    {
        await acceso.ExigirGestionaAsync(uid, org, ct);
        var f = await db.AsignacionesRol.AsNoTracking().Where(a => a.OrganizacionId == org && a.Rol.Codigo == "ORGANIZADOR_LIGAS")
            .Select(a => new { a.UsuarioId, a.Usuario.Email, a.Usuario.Nombre, a.Usuario.Apellidos }).ToListAsync(ct);
        return f.Select(x => new UsuarioOrganizadorDto(x.UsuarioId, x.Email, $"{x.Nombre} {x.Apellidos}".Trim())).ToList();
    }

    public async Task<List<OrganizadorLigaDto>> OrganizadoresAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        await GestionadaAsync(uid, comp, ct);
        var cuentas = await db.AsignacionesRol.AsNoTracking().Where(a => a.CompeticionId == comp && a.OrganizacionId == null && a.Rol.Codigo == "ORGANIZADOR_LIGAS")
            .Select(a => new { a.UsuarioId, a.Usuario.Email, a.Usuario.Nombre, a.Usuario.Apellidos }).ToListAsync(ct);
        var pend = await db.Invitaciones.AsNoTracking().Where(i => i.CompeticionId == comp && i.AplicadaEn == null).Select(i => i.Email).ToListAsync(ct);
        return cuentas.Select(x => new OrganizadorLigaDto(x.UsuarioId, x.Email, $"{x.Nombre} {x.Apellidos}".Trim(), false))
            .Concat(pend.Select(e => new OrganizadorLigaDto(null, e, null, true))).OrderBy(x => x.Email).ToList();
    }

    /// <summary>Devuelve "asignado" (ya tenía cuenta) o "invitado" (se activará al registrarse).</summary>
    public async Task<string> AsignarOrganizadorAsync(Guid uid, Guid comp, string email, CancellationToken ct)
    {
        var c = await CargarAsync(comp, ct);
        await acceso.ExigirGestionaAsync(uid, c.OrganizacionId, ct);
        ExigirAbierta(c);
        var mail = (email ?? "").Trim().ToLowerInvariant();
        if (!EmailRx.IsMatch(mail)) throw NegocioException.Invalido("Correo no válido.");
        var rol = await db.Roles.FirstAsync(r => r.Codigo == "ORGANIZADOR_LIGAS", ct);
        var u = await db.Usuarios.Where(x => x.Email == mail).Select(x => (Guid?)x.Id).FirstOrDefaultAsync(ct);
        var ahora = clock.GetUtcNow();
        if (u is null)
        {
            if (await db.Invitaciones.AnyAsync(i => i.CompeticionId == comp && i.Email == mail && i.AplicadaEn == null, ct))
                throw NegocioException.Conflicto("YA_INVITADO", "Ya está invitado como organizador de esta liga.");
            db.Invitaciones.Add(new Invitacion { Id = Guid.NewGuid(), OrganizacionId = c.OrganizacionId, Email = mail, RolId = rol.Id, CompeticionId = comp, CreatedAt = ahora, CaducaEn = ahora.AddDays(30) });
            await db.SaveChangesAsync(ct);
            if (invitaciones is not null)
            {
                var escuela = await db.Organizaciones.Where(o => o.Id == c.OrganizacionId).Select(o => o.Nombre).FirstAsync(ct);
                await invitaciones.EnviarAsync(mail, escuela, $"organizador/a de la liga «{c.Nombre}»", ct);
            }
            return "invitado";
        }
        if (await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == u && a.OrganizacionId == c.OrganizacionId && (a.Rol.Codigo == "ADMIN_ESCUELAS" || a.Rol.Codigo == "ORGANIZADOR_LIGAS"), ct))
            throw NegocioException.Conflicto("YA_ORGANIZA", "Ya organiza las ligas de esta organización.");
        if (await db.AsignacionesRol.AnyAsync(a => a.UsuarioId == u && a.RolId == rol.Id && a.CompeticionId == comp, ct))
            throw NegocioException.Conflicto("YA_ORGANIZA", "Ya es organizador de esta liga.");
        db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u.Value, RolId = rol.Id, CompeticionId = comp, CreatedAt = ahora });
        await db.SaveChangesAsync(ct);
        return "asignado";
    }

    public async Task RetirarInvitacionOrganizadorAsync(Guid uid, Guid comp, string email, CancellationToken ct)
    {
        var c = await CargarAsync(comp, ct);
        await acceso.ExigirGestionaAsync(uid, c.OrganizacionId, ct);
        var mail = (email ?? "").Trim().ToLowerInvariant();
        var inv = await db.Invitaciones.Where(i => i.CompeticionId == comp && i.Email == mail && i.AplicadaEn == null).ToListAsync(ct);
        if (inv.Count == 0) throw NegocioException.Invalido("Invitación no encontrada.");
        db.Invitaciones.RemoveRange(inv);
        await db.SaveChangesAsync(ct);
    }

    public async Task QuitarOrganizadorAsync(Guid uid, Guid comp, Guid usuarioId, CancellationToken ct)
    {
        var c = await CargarAsync(comp, ct);
        await acceso.ExigirGestionaAsync(uid, c.OrganizacionId, ct);
        var filas = await db.AsignacionesRol.Where(a => a.UsuarioId == usuarioId && a.CompeticionId == comp && a.OrganizacionId == null && a.Rol.Codigo == "ORGANIZADOR_LIGAS").ToListAsync(ct);
        if (filas.Count == 0) throw NegocioException.Invalido("Organizador no encontrado.");
        db.AsignacionesRol.RemoveRange(filas);
        await db.SaveChangesAsync(ct);
    }

    // ───────── helpers ─────────
    private static IQueryable<InscripcionDto> DatosInscripcion(IQueryable<Inscripcion> q) =>
        q.AsNoTracking().Select(i => new InscripcionDto(i.Id, i.Categoria.CompeticionId, i.EquipoId, i.Equipo.Nombre, i.Equipo.OrganizacionId,
            i.Equipo.Organizacion.Nombre, i.Estado.ToString().ToLower(), i.Fecha, i.CategoriaId, i.Categoria.Nombre));

    private static LigaDto Mapear(Competicion c) => new(
        c.Id, c.Nombre, c.Estado == CompeticionEstado.InscripcionAbierta ? "publicada" : c.Estado.ToCodigo().ToLowerInvariant(),
        c.OrganizacionId, c.Deporte.ToCodigo(), NombreDeporte(c.Deporte), c.Tipo.ToCodigo(), c.FechaInicio, c.FechaFin, c.CreatedAt,
        c.Visibilidad.ToCodigo(), c.PuntosVictoria, c.PuntosEmpate, c.PuntosDerrota, c.Formato.ToCodigo(), c.Desempate,
        c.JuegosPorSet, c.SetsPorPartido, c.SuperTiebreak, c.CategoriaEquipo);

    private static string NombreDeporte(DeporteTipo d) => d == DeporteTipo.Tenis ? "Tenis" : "Pádel";

    private static string? ValidarCategoria(string? c)
    {
        if (string.IsNullOrWhiteSpace(c)) return null;
        var v = c.Trim().ToUpperInvariant();
        return Categorias.Contains(v) ? v : throw NegocioException.Invalido("Categoría no válida.");
    }

    private static void AplicarMarcador(Competicion c, int? juegos, int? sets, bool superTb)
    {
        if (juegos is not (4 or 6 or 9)) throw NegocioException.Invalido("Los juegos por set deben ser 4, 6 o 9.");
        if (sets is not (1 or 3 or 5)) throw NegocioException.Invalido("Los sets por partido deben ser 1, 3 o 5.");
        c.JuegosPorSet = (short)juegos; c.SetsPorPartido = (short)sets; c.SuperTiebreak = superTb && sets > 1;
    }
}
