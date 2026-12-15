using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Escuela;

/// <summary>
/// Reglas de acceso que en Supabase eran funciones <c>app.*</c> (es_admin, admin_org, gestiona…) usadas por RLS.
/// Cada consulta se hace en nombre del usuario autenticado.
/// </summary>
public sealed class Acceso(IAppDbContext db)
{
    public Task<bool> EsAdminAsync(Guid uid, CancellationToken ct) =>
        db.AsignacionesRol.AnyAsync(a => a.UsuarioId == uid && a.Rol.Codigo == "ADMINISTRADOR", ct);

    public Task<bool> TieneRolAsync(Guid uid, Guid org, string[] codigos, CancellationToken ct) =>
        db.AsignacionesRol.AnyAsync(a => a.UsuarioId == uid && a.OrganizacionId == org && codigos.Contains(a.Rol.Codigo), ct);

    public Task<bool> EsMiembroAsync(Guid uid, Guid org, CancellationToken ct) =>
        db.AsignacionesRol.AnyAsync(a => a.UsuarioId == uid && a.OrganizacionId == org, ct);

    /// <summary>Administra la organización (personas, equipos, usuarios): ADMIN_ESCUELAS o ADMINISTRADOR.</summary>
    public async Task<bool> AdminOrgAsync(Guid uid, Guid org, CancellationToken ct) =>
        await EsAdminAsync(uid, ct) || await TieneRolAsync(uid, org, ["ADMIN_ESCUELAS"], ct);

    /// <summary>Gestiona la organización y sus competiciones: ADMIN_ESCUELAS, ORGANIZADOR_LIGAS o ADMINISTRADOR.</summary>
    public async Task<bool> GestionaAsync(Guid uid, Guid org, CancellationToken ct) =>
        await EsAdminAsync(uid, ct) || await TieneRolAsync(uid, org, ["ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS"], ct);

    public Task<bool> EntrenaEquipoAsync(Guid uid, Guid equipo, CancellationToken ct) =>
        db.EntrenadoresEquipo.AnyAsync(e => e.EquipoId == equipo && e.UsuarioId == uid, ct);

    /// <summary>¿Soy jugador del equipo o tutor de uno de sus jugadores?</summary>
    public Task<bool> ParticipaEnEquipoAsync(Guid uid, Guid equipo, CancellationToken ct) =>
        db.EquiposMiembros.AnyAsync(m => m.EquipoId == equipo &&
            (m.Jugador.UsuarioId == uid || db.TutoresJugador.Any(t => t.JugadorId == m.JugadorId && t.TutorUsuarioId == uid)), ct);

    public async Task ExigirAdminOrgAsync(Guid uid, Guid org, CancellationToken ct)
    {
        if (!await AdminOrgAsync(uid, org, ct)) throw NegocioException.Prohibido();
    }

    public async Task ExigirGestionaAsync(Guid uid, Guid org, CancellationToken ct)
    {
        if (!await GestionaAsync(uid, org, ct)) throw NegocioException.Prohibido();
    }
}
