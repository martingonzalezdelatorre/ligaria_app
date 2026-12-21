using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Grupos;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Ranking;

public sealed record PuestoDto(Guid UsuarioId, string Nombre, int Jugados, int Ganados, int Puntos, decimal Puntaje);
public sealed record EstadisticasDto(Guid UsuarioId, string Nombre, int Partidos, int Ganados, int SetsGanados, int SetsPerdidos,
    int JuegosGanados, int JuegosPerdidos, int PartidosConPuntos, int PuntosGanados, int PuntosPerdidos);

/// <summary>Rankings (global, de provincia, de localidad y de grupo) y estadísticas por jugador. Solo cuentan resultados confirmados: 10 puntos por victoria.</summary>
public sealed class RankingService(IAppDbContext db, TimeProvider clock)
{
    public const int PuntosPorVictoria = 10;

    private static string NombreCompleto(Usuario u)
    {
        if (!string.IsNullOrWhiteSpace(u.Apodo)) return u.Apodo!.Trim();
        var n = ((u.Nombre ?? "") + " " + (u.Apellidos ?? "")).Trim();
        return n.Length > 0 ? n : "Jugador";
    }
    private static string NombreCorto(Usuario u) => !string.IsNullOrWhiteSpace(u.Apodo) ? u.Apodo!.Trim() : !string.IsNullOrWhiteSpace(u.Nombre) ? u.Nombre!.Trim() : "Jugador";

    /// <summary>Sin deporte se suman los tres.</summary>
    private static Deporte? Filtro(string? deporte) => string.IsNullOrWhiteSpace(deporte) ? null
        : CodigosParse.DeCodigo<Deporte>(deporte) ?? throw NegocioException.Invalido("Deporte no válido.");

    private async Task<List<PuestoDto>> RankingDeAsync(List<Usuario> usuarios, Guid? grupo, Func<Usuario, string> nombre, int limite, CancellationToken ct, string? deporte)
    {
        var ids = usuarios.Select(u => u.Id).ToHashSet();
        var rs = (await ResultadosConfirmados.CargarAsync(db, clock.GetUtcNow(), ids, grupo, ct, Filtro(deporte))).GroupBy(r => r.UsuarioId).ToDictionary(g => g.Key, g => (J: g.Count(), G: g.Count(x => x.Gano)));
        return usuarios.Select(u =>
            {
                var (j, g) = rs.GetValueOrDefault(u.Id);
                return new PuestoDto(u.Id, nombre(u), j, g, g * PuntosPorVictoria, j == 0 ? 0m : Math.Round((decimal)g / j, 4));
            })
            .OrderByDescending(p => p.Puntos).ThenByDescending(p => p.Puntaje).ThenByDescending(p => p.Jugados).ThenBy(p => p.Nombre, StringComparer.CurrentCultureIgnoreCase)
            .Take(limite).ToList();
    }

    public async Task<List<PuestoDto>> GlobalAsync(Guid uid, int limite, CancellationToken ct, string? deporte = null) =>
        await RankingDeAsync(await db.Usuarios.AsNoTracking().Where(u => u.RankingGlobal && u.Activo).ToListAsync(ct), null, NombreCompleto, Math.Max(limite, 1), ct, deporte);

    public async Task<List<PuestoDto>> ProvinciaAsync(Guid uid, int limite, CancellationToken ct, string? deporte = null)
    {
        var yo = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(u => u.Id == uid, ct);
        var prov = yo?.Provincia?.Trim().ToLower();
        if (string.IsNullOrEmpty(prov)) return [];
        var us = (await db.Usuarios.AsNoTracking().Where(u => u.RankingProvincia && u.Activo && u.Provincia != null).ToListAsync(ct)).Where(u => u.Provincia!.Trim().ToLower() == prov).ToList();
        return await RankingDeAsync(us, null, NombreCompleto, Math.Max(limite, 1), ct, deporte);
    }

    public async Task<List<PuestoDto>> LocalidadAsync(Guid uid, int limite, CancellationToken ct, string? deporte = null)
    {
        var yo = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(u => u.Id == uid, ct);
        var loc = yo?.Localidad?.Trim().ToLower(); var prov = (yo?.Provincia ?? "").Trim().ToLower();
        if (string.IsNullOrEmpty(loc)) return [];
        var us = (await db.Usuarios.AsNoTracking().Where(u => u.RankingLocalidad && u.Activo && u.Localidad != null).ToListAsync(ct))
            .Where(u => u.Localidad!.Trim().ToLower() == loc && (u.Provincia ?? "").Trim().ToLower() == prov).ToList();
        return await RankingDeAsync(us, null, NombreCompleto, Math.Max(limite, 1), ct, deporte);
    }

    /// <summary>Todos los miembros del grupo, con los partidos jugados en ese grupo.</summary>
    public async Task<List<PuestoDto>> GrupoAsync(Guid uid, Guid grupo, CancellationToken ct, string? deporte = null)
    {
        if (!await db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var us = await db.GruposMiembros.AsNoTracking().Where(m => m.GrupoId == grupo).Select(m => m.Usuario).ToListAsync(ct);
        return await RankingDeAsync(us, grupo, NombreCorto, int.MaxValue, ct, deporte);
    }

    // ───────── Estadísticas ─────────
    private async Task<List<EstadisticasDto>> EstadisticasDeAsync(List<Usuario> usuarios, CancellationToken ct, string? deporte)
    {
        var ids = usuarios.Select(u => u.Id).ToHashSet();
        var por = (await ResultadosConfirmados.CargarAsync(db, clock.GetUtcNow(), ids, null, ct, Filtro(deporte))).ToLookup(r => r.UsuarioId);
        return usuarios.Select(u =>
        {
            var rs = por[u.Id].ToList();
            var conP = rs.Where(r => r.PuntosGanados is not null).ToList();
            return new EstadisticasDto(u.Id, NombreCompleto(u), rs.Count, rs.Count(r => r.Gano), rs.Sum(r => r.SetsGanados), rs.Sum(r => r.SetsPerdidos),
                rs.Sum(r => r.JuegosGanados), rs.Sum(r => r.JuegosPerdidos), conP.Count, conP.Sum(r => r.PuntosGanados!.Value), conP.Sum(r => r.PuntosPerdidos!.Value));
        }).ToList();
    }

    public async Task<EstadisticasDto> MiasAsync(Guid uid, CancellationToken ct, string? deporte = null)
    {
        var u = await db.Usuarios.AsNoTracking().FirstOrDefaultAsync(x => x.Id == uid, ct) ?? throw NegocioException.NoEncontrado("Usuario no encontrado.");
        return (await EstadisticasDeAsync([u], ct, deporte)).Single();
    }

    public async Task<List<EstadisticasDto>> GrupoEstadisticasAsync(Guid uid, Guid grupo, CancellationToken ct, string? deporte = null)
    {
        if (!await db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var us = await db.GruposMiembros.AsNoTracking().Where(m => m.GrupoId == grupo).Select(m => m.Usuario).ToListAsync(ct);
        return await EstadisticasDeAsync(us, ct, deporte);
    }
}
