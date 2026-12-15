using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Derechos;

/// <summary>Datos de la cuenta del usuario y de su organización.</summary>
public sealed class CuentaService(IAppDbContext db, Acceso acceso)
{
    private static string? Limpia(string? s, int max) { var t = s?.Trim(); return string.IsNullOrEmpty(t) ? null : t[..Math.Min(t.Length, max)]; }

    public async Task<PerfilDto> PerfilAsync(Guid uid, CancellationToken ct)
    {
        var u = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(x => x.Id == uid, ct) ?? throw NegocioException.Prohibido();
        return new((u.Nombre ?? "").Trim(), u.Telefono ?? "");
    }

    public async Task GuardarPerfilAsync(Guid uid, GuardarPerfilRequest r, CancellationToken ct)
    {
        var u = await db.Usuarios.FirstOrDefaultAsync(x => x.Id == uid, ct) ?? throw NegocioException.Prohibido();
        u.Nombre = Limpia(r.Nombre, 120); u.Telefono = Limpia(r.Telefono, 40);
        await db.SaveChangesAsync(ct);
    }

    private async Task<bool> PuedeEditarAsync(Guid uid, Guid org, CancellationToken ct) =>
        await acceso.EsAdminAsync(uid, ct) || await acceso.TieneRolAsync(uid, org, ["ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS"], ct);

    /// <summary>La ve cualquier miembro de la organización.</summary>
    public async Task<OrganizacionDto> OrganizacionAsync(Guid uid, Guid org, CancellationToken ct)
    {
        if (!await acceso.EsAdminAsync(uid, ct) && !await acceso.EsMiembroAsync(uid, org, ct)) throw NegocioException.Prohibido();
        var o = await db.Organizaciones.AsNoTracking().FirstOrDefaultAsync(x => x.Id == org, ct) ?? throw NegocioException.NoEncontrado("Organización no encontrada.");
        return new(o.Id, o.Nombre, o.Cif ?? "", o.Ciudad ?? "", o.Direccion ?? "", o.CodigoPostal ?? "", o.Provincia ?? "", o.Telefono ?? "", o.EmailContacto ?? "", o.Web ?? "");
    }

    public async Task GuardarOrganizacionAsync(Guid uid, Guid org, GuardarOrganizacionRequest r, CancellationToken ct)
    {
        if (!await PuedeEditarAsync(uid, org, ct)) throw NegocioException.Prohibido("Sin permiso para editar esta organización.");
        var nombre = Limpia(r.Nombre, 160) ?? throw NegocioException.Invalido("El nombre es obligatorio.");
        var o = await db.Organizaciones.FirstOrDefaultAsync(x => x.Id == org, ct) ?? throw NegocioException.NoEncontrado("Organización no encontrada.");
        var clave = nombre.ToLowerInvariant();
        if (await db.Organizaciones.AnyAsync(x => x.Tipo == o.Tipo && x.Id != org && x.Nombre.ToLower() == clave, ct))
            throw NegocioException.Conflicto("ORGANIZACION_EXISTE", "Ya existe otra entidad con ese nombre.");
        o.Nombre = nombre; o.Cif = Limpia(r.Cif, 30); o.Ciudad = Limpia(r.Ciudad, 120); o.Direccion = Limpia(r.Direccion, 200);
        o.CodigoPostal = Limpia(r.CodigoPostal, 12); o.Provincia = Limpia(r.Provincia, 120); o.Telefono = Limpia(r.Telefono, 40);
        o.EmailContacto = Limpia(r.EmailContacto, 254); o.Web = Limpia(r.Web, 200);
        await db.SaveChangesAsync(ct);
    }
}
