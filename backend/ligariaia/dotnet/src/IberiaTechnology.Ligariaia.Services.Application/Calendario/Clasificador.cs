using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Calendario;

/// <summary>
/// Clasificación de una competición (sustituye a las vistas <c>clasificacion</c> y <c>v_clasificacion_competicion</c>):
/// solo la fase de liga, por categoría y grupo, con desempates configurables.
/// </summary>
public sealed class Clasificador(IAppDbContext db)
{
    public async Task<List<FilaClasificacionDto>> CalcularAsync(Guid competicion, CancellationToken ct)
    {
        var c = await db.Competiciones.AsNoTracking().FirstAsync(x => x.Id == competicion, ct);
        var criterios = c.Desempate.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);

        var insc = await db.Inscripciones.AsNoTracking()
            .Where(i => i.Categoria.CompeticionId == competicion && i.Estado == InscripcionEstado.Aceptada)
            .Select(i => new { i.Id, i.CategoriaId, Categoria = i.Categoria.Nombre, i.EquipoId, Equipo = i.Equipo.Nombre, Escuela = i.Equipo.Organizacion.Nombre, i.Grupo })
            .ToListAsync(ct);

        var encs = await db.Encuentros.AsNoTracking()
            .Where(e => e.Jornada.Categoria.CompeticionId == competicion && e.Jornada.Fase == JornadaFase.Liga && e.VisitanteInscripcionId != null
                        && (e.Estado == EncuentroEstado.Finalizado || e.Estado == EncuentroEstado.NoPresentado))
            .Select(e => new { e.Id, Local = e.LocalInscripcionId, Visit = e.VisitanteInscripcionId!.Value, e.PuntosLocal, e.PuntosVisitante, e.Estado })
            .ToListAsync(ct);
        var finalizados = encs.Where(e => e.Estado == EncuentroEstado.Finalizado).Select(e => e.Id).ToHashSet();
        var sets = await db.SetsPartido.AsNoTracking()
            .Where(s => s.Partido.Encuentro.Jornada.Categoria.CompeticionId == competicion && s.Partido.Encuentro.Jornada.Fase == JornadaFase.Liga
                        && s.Partido.Encuentro.Estado == EncuentroEstado.Finalizado)
            .Select(s => new { s.Partido.EncuentroId, s.JuegosLocal, s.JuegosVisitante }).ToListAsync(ct);

        int Pts(int pf, int pc) => pf > pc ? c.PuntosVictoria : pf == pc ? c.PuntosEmpate : c.PuntosDerrota;

        var acum = insc.ToDictionary(i => i.Id, _ => new Acum());
        var duelos = new List<(Guid Insc, Guid Rival, int Pts)>();
        foreach (var e in encs)
        {
            foreach (var (yo, rival, pf, pc) in new[] { (e.Local, e.Visit, (int)e.PuntosLocal, (int)e.PuntosVisitante), (e.Visit, e.Local, (int)e.PuntosVisitante, (int)e.PuntosLocal) })
            {
                if (!acum.TryGetValue(yo, out var a)) continue;
                a.Pj++; a.Favor += pf; a.Contra += pc;
                if (pf > pc) a.Pg++; else if (pf == pc) a.Pe++; else a.Pp++;
                duelos.Add((yo, rival, Pts(pf, pc)));
            }
        }
        var encPorId = encs.ToDictionary(e => e.Id);
        foreach (var s in sets)
        {
            if (!finalizados.Contains(s.EncuentroId)) continue;
            var e = encPorId[s.EncuentroId];
            if (acum.TryGetValue(e.Local, out var l)) { if (s.JuegosLocal > s.JuegosVisitante) l.SetsF++; else if (s.JuegosLocal < s.JuegosVisitante) l.SetsC++; l.JuegosF += s.JuegosLocal; l.JuegosC += s.JuegosVisitante; }
            if (acum.TryGetValue(e.Visit, out var v)) { if (s.JuegosVisitante > s.JuegosLocal) v.SetsF++; else if (s.JuegosVisitante < s.JuegosLocal) v.SetsC++; v.JuegosF += s.JuegosVisitante; v.JuegosC += s.JuegosLocal; }
        }
        int Total(Guid id) { var a = acum[id]; return a.Pg * c.PuntosVictoria + a.Pe * c.PuntosEmpate + a.Pp * c.PuntosDerrota; }

        var filas = insc.Select(i =>
        {
            var a = acum[i.Id];
            var puntos = Total(i.Id);
            // Puntos obtenidos contra los rivales con los mismos puntos totales (mini-liga entre empatados).
            var enfrentamiento = duelos.Where(d => d.Insc == i.Id && acum.ContainsKey(d.Rival) && Total(d.Rival) == puntos).Sum(d => d.Pts);
            var claves = new int[4];
            for (var n = 0; n < 4; n++)
                claves[n] = n >= criterios.Length ? 0 : criterios[n] switch
                {
                    "ENFRENTAMIENTO" => enfrentamiento,
                    "DIF_PARTIDOS" => a.Favor - a.Contra,
                    "DIF_SETS" => a.SetsF - a.SetsC,
                    "DIF_JUEGOS" => a.JuegosF - a.JuegosC,
                    _ => 0,
                };
            return (i, a, puntos, claves);
        }).ToList();

        var res = new List<FilaClasificacionDto>();
        foreach (var grupo in filas.GroupBy(f => (f.i.CategoriaId, f.i.Grupo)))
        {
            var orden = grupo.OrderByDescending(f => f.puntos).ThenByDescending(f => f.claves[0]).ThenByDescending(f => f.claves[1])
                .ThenByDescending(f => f.claves[2]).ThenByDescending(f => f.claves[3]).ThenBy(f => f.i.Equipo, StringComparer.OrdinalIgnoreCase).ToList();
            for (var p = 0; p < orden.Count; p++)
            {
                var (i, a, puntos, _) = orden[p];
                res.Add(new FilaClasificacionDto(competicion, i.CategoriaId, p + 1, i.EquipoId, i.Equipo, i.Escuela, a.Pj, a.Pg, a.Pe, a.Pp, puntos,
                    a.Favor, a.Contra, a.SetsF, a.SetsC, a.JuegosF, a.JuegosC, i.Categoria, i.Grupo, i.Id));
            }
        }
        return res;
    }

    private sealed class Acum { public int Pj, Pg, Pe, Pp, Favor, Contra, SetsF, SetsC, JuegosF, JuegosC; }
}
