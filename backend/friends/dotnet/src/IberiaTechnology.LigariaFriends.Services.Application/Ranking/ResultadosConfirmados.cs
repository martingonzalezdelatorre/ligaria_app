using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Amistosos;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Ranking;

/// <summary>Un partido con resultado confirmado visto desde un jugador. En dobles los sets, juegos y puntos son los de su pareja.</summary>
public sealed record ResultadoJugador(Guid UsuarioId, bool Gano, int SetsGanados, int SetsPerdidos, int JuegosGanados, int JuegosPerdidos, int? PuntosGanados, int? PuntosPerdidos);

/// <summary>Resultados de amistosos y partidos de liga que cuentan para rankings y estadísticas: solo los confirmados por todos o por el paso del plazo.</summary>
public static class ResultadosConfirmados
{
    public static async Task<List<ResultadoJugador>> CargarAsync(IAppDbContext db, DateTimeOffset ahora, IReadOnlyCollection<Guid>? usuarios, Guid? grupo, CancellationToken ct, Deporte? deporte = null)
    {
        var res = new List<ResultadoJugador>();
        bool Quiere(Guid u) => usuarios is null || usuarios.Contains(u);

        // ───── Amistosos ─────
        var qa = db.Amistosos.AsNoTracking().Where(a => a.Estado == PartidoEstado.Jugado && a.Ganador != null);
        if (grupo is not null) qa = qa.Where(a => a.GrupoId == grupo);
        if (deporte is not null) qa = qa.Where(a => a.Deporte == deporte);
        var am = await qa.Select(a => new
        {
            a.Id, a.Ganador, a.ResultadoAt,
            Jug = a.Jugadores.Select(j => new { j.UsuarioId, j.Lado }).ToList(),
            Sets = a.Sets.Select(s => new { s.JuegosLocal, s.JuegosVisitante }).ToList(),
        }).ToListAsync(ct);
        var aIds = am.Select(a => a.Id).ToList();
        var confA = (await db.Confirmaciones.AsNoTracking().Where(c => c.AmistosoId != null && aIds.Contains(c.AmistosoId.Value)).ToListAsync(ct))
            .GroupBy(c => c.AmistosoId!.Value).ToDictionary(g => g.Key, g => g.Count());
        var ptsA = await db.ResultadosPuntosAmistoso.AsNoTracking().Where(p => aIds.Contains(p.AmistosoId)).ToDictionaryAsync(p => p.AmistosoId, ct);
        foreach (var a in am)
        {
            if (!ResultadosCompartidos.EstaConfirmado(a.Jug.Count, confA.GetValueOrDefault(a.Id), a.ResultadoAt, ahora)) continue;
            int sl = a.Sets.Count(s => s.JuegosLocal > s.JuegosVisitante), sv = a.Sets.Count(s => s.JuegosLocal < s.JuegosVisitante);
            int jl = a.Sets.Sum(s => s.JuegosLocal), jv = a.Sets.Sum(s => s.JuegosVisitante);
            ptsA.TryGetValue(a.Id, out var p);
            foreach (var j in a.Jug.Where(j => Quiere(j.UsuarioId)))
            {
                var local = j.Lado == Lado.Local;
                res.Add(new(j.UsuarioId, j.Lado == a.Ganador, local ? sl : sv, local ? sv : sl, local ? jl : jv, local ? jv : jl,
                    p is null ? null : local ? p.PuntosLocal : p.PuntosVisitante, p is null ? null : local ? p.PuntosVisitante : p.PuntosLocal));
            }
        }

        // ───── Partidos de liga ─────
        var qp = db.Partidos.AsNoTracking().Where(p => p.Estado == PartidoEstado.Jugado && p.Ganador != null);
        if (grupo is not null) qp = qp.Where(p => p.Liga.GrupoId == grupo);
        if (deporte is not null) qp = qp.Where(p => p.Liga.Deporte == deporte);
        var pa = await qp.Select(p => new
        {
            p.Id, p.Ganador, p.ResultadoAt, p.LocalId, p.VisitanteId,
            Sets = p.Sets.Select(s => new { s.JuegosLocal, s.JuegosVisitante }).ToList(),
        }).ToListAsync(ct);
        if (pa.Count > 0)
        {
            var pIds = pa.Select(p => p.Id).ToList();
            var parts = pa.SelectMany(p => new[] { p.LocalId, p.VisitanteId }).Distinct().ToList();
            var jug = (await db.ParticipantesJugadores.AsNoTracking().Where(j => parts.Contains(j.ParticipanteId)).ToListAsync(ct))
                .GroupBy(j => j.ParticipanteId).ToDictionary(g => g.Key, g => g.Select(j => j.UsuarioId).ToList());
            var confP = (await db.Confirmaciones.AsNoTracking().Where(c => c.PartidoId != null && pIds.Contains(c.PartidoId.Value)).ToListAsync(ct))
                .GroupBy(c => c.PartidoId!.Value).ToDictionary(g => g.Key, g => g.Count());
            var ptsP = await db.ResultadosPuntos.AsNoTracking().Where(p => pIds.Contains(p.PartidoId)).ToDictionaryAsync(p => p.PartidoId, ct);
            foreach (var p in pa)
            {
                var jl0 = jug.GetValueOrDefault(p.LocalId) ?? []; var jv0 = jug.GetValueOrDefault(p.VisitanteId) ?? [];
                if (!ResultadosCompartidos.EstaConfirmado(jl0.Count + jv0.Count, confP.GetValueOrDefault(p.Id), p.ResultadoAt, ahora)) continue;
                int sl = p.Sets.Count(s => s.JuegosLocal > s.JuegosVisitante), sv = p.Sets.Count(s => s.JuegosLocal < s.JuegosVisitante);
                int jl = p.Sets.Sum(s => s.JuegosLocal), jv = p.Sets.Sum(s => s.JuegosVisitante);
                ptsP.TryGetValue(p.Id, out var pt);
                foreach (var (us, local) in jl0.Select(u => (u, true)).Concat(jv0.Select(u => (u, false))).Where(x => Quiere(x.Item1)))
                    res.Add(new(us, local == (p.Ganador == Lado.Local), local ? sl : sv, local ? sv : sl, local ? jl : jv, local ? jv : jl,
                        pt is null ? null : local ? pt.PuntosLocal : pt.PuntosVisitante, pt is null ? null : local ? pt.PuntosVisitante : pt.PuntosLocal));
            }
        }
        return res;
    }
}
