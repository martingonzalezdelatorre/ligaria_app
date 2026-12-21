using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;

namespace IberiaTechnology.LigariaFriends.Services.Application.Ligas;

/// <summary>
/// Liguillas de pickleball según el Reglamento Técnico RFET 2025, III.D.1: 2 puntos por ganar, 1 por perder en pista y −5 por
/// W.O. o abandono injustificado; desempate por enfrentamientos directos, diferencia de juegos y de puntos entre los empatados.
/// El reglamento no puntúa las incidencias justificadas: aquí un W.O. justificado suma 0 y un abandono justificado, 1 (se jugó en pista).
/// En <see cref="FilaClasificacionDto"/>, «sets» son los juegos del reglamento y «juegos», sus puntos.
/// </summary>
public static class ReglasPickleball
{
    public sealed record Partido(Guid Local, Guid Visitante, Lado Ganador, Incidencia? Incidencia, bool Justificada, IReadOnlyList<(int Local, int Visitante)> Juegos);

    /// <summary>Marcador de un partido no terminado: ninguno con un W.O.; con un abandono, los juegos disputados.</summary>
    public static void ValidarParcial(IReadOnlyList<SetRequest> juegos, int paraGanar, Incidencia incidencia)
    {
        if (incidencia == Incidencia.Incomparecencia && juegos.Count > 0) throw NegocioException.Invalido("Un partido no presentado no tiene marcador.");
        if (juegos.Count > 2 * paraGanar - 1 || juegos.Any(s => s.Local is < 0 or > 99 || s.Visitante is < 0 or > 99))
            throw NegocioException.Invalido("Marcador no válido.");
    }

    /// <summary>Juegos que cuentan para desempatar: un W.O. es X-0 y un abandono se completa a favor de quien gana.</summary>
    private static List<(int Local, int Visitante)> Completar(Partido p, int paraGanar, int puntosJuego)
    {
        if (p.Incidencia is null) return [.. p.Juegos];
        var local = p.Ganador == Lado.Local;
        var juegos = p.Juegos.Select(j => local ? (G: j.Local, P: j.Visitante) : (G: j.Visitante, P: j.Local)).ToList();
        if (juegos.Count > 0)
        {
            var (g, pe) = juegos[^1];
            if (Math.Max(g, pe) < puntosJuego || Math.Abs(g - pe) < 2) juegos[^1] = (Math.Max(puntosJuego, pe + 2), pe);
        }
        while (juegos.Count(j => j.G > j.P) < paraGanar) juegos.Add((puntosJuego, 0));
        return [.. juegos.Select(j => local ? (j.G, j.P) : (j.P, j.G))];
    }

    public static List<FilaClasificacionDto> Clasificar(IReadOnlyList<(Guid Id, string Nombre)> participantes, IReadOnlyList<Partido> partidos, int paraGanar, int puntosJuego)
    {
        var completos = partidos.Select(p => p with { Juegos = Completar(p, paraGanar, puntosJuego) }).ToList();
        var filas = participantes.Select(x =>
        {
            int pj = 0, pg = 0, pp = 0, jf = 0, jc = 0, pf = 0, pc = 0, puntos = 0;
            foreach (var m in completos.Where(m => m.Local == x.Id || m.Visitante == x.Id))
            {
                var local = m.Local == x.Id;
                var gana = local == (m.Ganador == Lado.Local);
                pj++;
                if (gana) { pg++; puntos += 2; }
                else
                {
                    pp++;
                    puntos += m.Incidencia switch { null => 1, _ when !m.Justificada => -5, Incidencia.Abandono => 1, _ => 0 };
                }
                foreach (var (l, v) in m.Juegos)
                {
                    var (mios, suyos) = local ? (l, v) : (v, l);
                    if (mios > suyos) jf++; else if (suyos > mios) jc++;
                    pf += mios; pc += suyos;
                }
            }
            return new FilaClasificacionDto(x.Id, x.Nombre, pj, pg, pp, jf, jc, jf - jc, pf, pc, pf - pc, puntos);
        }).ToList();

        return filas.GroupBy(f => f.Puntos).OrderByDescending(g => g.Key).SelectMany(g => Desempatar([.. g], completos)).ToList();
    }

    /// <summary>Aplica los criterios solo entre los empatados; si un criterio separa a alguno, cada subgrupo vuelve a empezar por el primero.</summary>
    private static IEnumerable<FilaClasificacionDto> Desempatar(List<FilaClasificacionDto> empatados, List<Partido> partidos)
    {
        if (empatados.Count < 2) return empatados;
        var ids = empatados.Select(f => f.ParticipanteId).ToHashSet();
        var entreEllos = partidos.Where(p => ids.Contains(p.Local) && ids.Contains(p.Visitante)).ToList();

        int Suma(Guid id, Func<Partido, bool, int> valor) =>
            entreEllos.Where(p => p.Local == id || p.Visitante == id).Sum(p => valor(p, p.Local == id));

        Func<Partido, bool, int>[] criterios =
        [
            (p, local) => local == (p.Ganador == Lado.Local) ? 1 : 0,
            (p, local) => p.Juegos.Sum(j => Math.Sign(local ? j.Local - j.Visitante : j.Visitante - j.Local)),
            (p, local) => p.Juegos.Sum(j => local ? j.Local - j.Visitante : j.Visitante - j.Local),
        ];
        foreach (var criterio in criterios)
        {
            var grupos = empatados.GroupBy(f => Suma(f.ParticipanteId, criterio)).OrderByDescending(g => g.Key).ToList();
            if (grupos.Count > 1) return grupos.SelectMany(g => Desempatar([.. g], partidos));
        }
        return empatados.OrderBy(f => f.Nombre, StringComparer.CurrentCultureIgnoreCase);
    }
}
