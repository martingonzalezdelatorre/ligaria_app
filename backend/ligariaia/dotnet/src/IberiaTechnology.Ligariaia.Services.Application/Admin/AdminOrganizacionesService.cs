using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Admin;

public sealed record OrganizacionAdminDto(Guid Id, string Nombre, string Tipo, string? Ciudad, bool Activa, int Administradores);
public sealed record CrearOrganizacionRequest(string Nombre, string Tipo, string? Ciudad);

/// <summary>Administración de la plataforma: todas las organizaciones (solo el rol ADMINISTRADOR).</summary>
public sealed class AdminOrganizacionesService(IAppDbContext db, Acceso acceso, TimeProvider clock)
{
    private async Task ExigirAdminAsync(Guid uid, CancellationToken ct)
    {
        if (!await acceso.EsAdminAsync(uid, ct)) throw NegocioException.Prohibido("Solo el administrador de la plataforma puede hacer esto.");
    }

    public async Task<List<OrganizacionAdminDto>> ListarAsync(Guid uid, CancellationToken ct)
    {
        await ExigirAdminAsync(uid, ct);
        var f = await db.Organizaciones.AsNoTracking().OrderBy(o => o.Nombre).Select(o => new
        {
            o.Id, o.Nombre, o.Tipo, o.Ciudad, o.Activa,
            Admins = db.AsignacionesRol.Count(a => a.OrganizacionId == o.Id && (a.Rol.Codigo == "ADMIN_ESCUELAS" || a.Rol.Codigo == "ORGANIZADOR_LIGAS")),
        }).ToListAsync(ct);
        return f.Select(o => new OrganizacionAdminDto(o.Id, o.Nombre, o.Tipo.ToCodigo(), o.Ciudad, o.Activa, o.Admins)).ToList();
    }

    public async Task<Guid> CrearAsync(Guid uid, CrearOrganizacionRequest r, CancellationToken ct)
    {
        await ExigirAdminAsync(uid, ct);
        var nombre = (r.Nombre ?? "").Trim();
        if (nombre.Length == 0) throw NegocioException.Invalido("El nombre es obligatorio.");
        if (nombre.Length > 160) throw NegocioException.Invalido("El nombre es demasiado largo.");
        var tipo = CodigosParse.DeCodigo<OrganizacionTipo>(r.Tipo) ?? throw NegocioException.Invalido("Tipo de organización no válido.");
        var ciudad = string.IsNullOrWhiteSpace(r.Ciudad) ? null : r.Ciudad.Trim();
        if (ciudad is { Length: > 120 }) throw NegocioException.Invalido("La ciudad es demasiado larga.");
        var clave = nombre.ToLowerInvariant();
        if (await db.Organizaciones.AnyAsync(x => x.Tipo == tipo && x.Nombre.ToLower() == clave, ct))
            throw NegocioException.Conflicto("ORGANIZACION_EXISTE", "Ya existe otra entidad con ese nombre.");
        var ahora = clock.GetUtcNow();
        // Creada por el administrador: también empieza en prueba; el plan se cambia desde la gestión de suscripciones.
        var o = new Organizacion
        {
            Id = Guid.NewGuid(), Nombre = nombre, Tipo = tipo, Ciudad = ciudad, Activa = true, CreatedAt = ahora,
            Plan = PlanTipo.Prueba, PruebaHasta = ahora.AddDays(Suscripciones.Planes.DiasPrueba),
        };
        db.Organizaciones.Add(o);
        await db.SaveChangesAsync(ct);
        return o.Id;
    }
}
