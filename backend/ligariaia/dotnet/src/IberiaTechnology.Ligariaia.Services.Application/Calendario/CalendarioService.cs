using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Ligas;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Calendario;

/// <summary>Generación de calendarios: liga (con grupos en formato MIXTO), eliminatoria y playoff.</summary>
public sealed class CalendarioService(IAppDbContext db, LigasService ligas, Clasificador clasificador, Notificaciones.Notificador? avisos = null)
{
    // ───────── Algoritmos puros (sin base de datos) ─────────

    /// <summary>Orden estándar de un cuadro de p plazas (potencia de 2): emparejamientos en pares consecutivos.</summary>
    public static int[] SemillasLlave(int p)
    {
        var arr = new List<int> { 1 };
        var tam = 1;
        while (tam < p)
        {
            var nuevo = new List<int>();
            foreach (var s in arr) { nuevo.Add(s); nuevo.Add(2 * tam + 1 - s); }
            arr = nuevo; tam *= 2;
        }
        return [.. arr];
    }

    /// <summary>Plazas de un cuadro de eliminatoria (null = pase directo) para los equipos ordenados por cabeza de serie.</summary>
    public static List<Guid?> Plazas(IReadOnlyList<Guid> equipos)
    {
        var n = equipos.Count;
        var p = 1;
        while (p < n) p *= 2;
        return SemillasLlave(p).Select(s => s <= n ? (Guid?)equipos[s - 1] : null).ToList();
    }

    /// <summary>Emparejamientos de una liga todos contra todos (método del círculo) con localía equilibrada.</summary>
    public static List<(int Jornada, Guid Local, Guid Visitante)> RoundRobin(IReadOnlyList<Guid> equipos, int vueltas)
    {
        var res = new List<(int, Guid, Guid)>();
        if (equipos.Count < 2) return res;
        var t = equipos.Select(e => (Guid?)e).ToList();
        if (t.Count % 2 == 1) t.Add(null);
        var m = t.Count;
        var bal = new Dictionary<Guid, int>();
        var orient = new Dictionary<string, Guid>();
        var num = 0;
        for (var v = 1; v <= vueltas; v++)
            for (var r = 0; r <= m - 2; r++)
            {
                num++;
                var pos = new Guid?[m];
                pos[0] = t[0];
                for (var k = 1; k < m; k++) pos[k] = t[1 + (((k - 1 - r) % (m - 1)) + (m - 1)) % (m - 1)];
                for (var i = 1; i <= m / 2; i++)
                {
                    var a = pos[i - 1]; var b = pos[m - i];
                    if (a is null || b is null) continue; // descanso
                    var clave = string.CompareOrdinal(a.ToString(), b.ToString()) < 0 ? $"{a}|{b}" : $"{b}|{a}";
                    if (v == 1)
                    {
                        bal.TryGetValue(a.Value, out var ba); bal.TryGetValue(b.Value, out var bb);
                        if (ba > bb || (ba == bb && (r + i) % 2 == 1)) (a, b) = (b, a);
                        bal[a.Value] = (bal.TryGetValue(a.Value, out var x) ? x : 0) + 1;
                        bal[b.Value] = (bal.TryGetValue(b.Value, out var y) ? y : 0) - 1;
                        orient[clave] = a.Value;
                    }
                    else if (orient[clave] == a) (a, b) = (b, a);
                    res.Add((num, a.Value, b.Value));
                }
            }
        return res;
    }

    // ───────── Operaciones ─────────
    private async Task<Competicion> GestionadaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var c = await db.Competiciones.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw NegocioException.NoEncontrado("Competición no encontrada.");
        if (!await ligas.GestionaCompAsync(uid, c, ct)) throw NegocioException.Prohibido("Sin permiso para gestionar esta liga.");
        if (c.Estado is CompeticionEstado.Finalizada or CompeticionEstado.Cancelada) throw NegocioException.Invalido("La competición ya no admite cambios.");
        return c;
    }

    private static void ValidarPartidos(int ind, int dob)
    {
        if (ind < 0 || dob < 0 || ind + dob < 1) throw NegocioException.Invalido("El encuentro necesita al menos un partido.");
    }

    private async Task ExigirSinResultadosAsync(Guid comp, CancellationToken ct)
    {
        if (await db.Encuentros.AnyAsync(e => e.Jornada.Categoria.CompeticionId == comp && e.Estado != EncuentroEstado.Programado && e.VisitanteInscripcionId != null, ct))
            throw NegocioException.Invalido("Ya hay resultados registrados; no se puede regenerar.");
    }

    private void AnadirPartidos(Guid encuentroId, int ind, int dob, bool padel)
    {
        short orden = 0;
        for (var i = 0; i < ind; i++) db.Partidos.Add(new Partido { Id = Guid.NewGuid(), EncuentroId = encuentroId, Orden = ++orden, Tipo = padel ? PartidoTipo.Dobles : PartidoTipo.Individual });
        for (var i = 0; i < dob; i++) db.Partidos.Add(new Partido { Id = Guid.NewGuid(), EncuentroId = encuentroId, Orden = ++orden, Tipo = PartidoTipo.Dobles });
    }

    private async Task BorrarJornadasAsync(Guid categoria, JornadaFase? fase, CancellationToken ct)
    {
        var js = await db.Jornadas.Where(j => j.CategoriaId == categoria && (fase == null || j.Fase == fase)).ToListAsync(ct);
        if (js.Count == 0) return;
        var ids = js.Select(j => j.Id).ToList();
        var encs = await db.Encuentros.Where(e => ids.Contains(e.JornadaId)).ToListAsync(ct);
        var eids = encs.Select(e => e.Id).ToList();
        var parts = await db.Partidos.Where(p => eids.Contains(p.EncuentroId)).ToListAsync(ct);
        var pids = parts.Select(p => p.Id).ToList();
        db.SetsPartido.RemoveRange(await db.SetsPartido.Where(s => pids.Contains(s.PartidoId)).ToListAsync(ct));
        db.PartidosJugadores.RemoveRange(await db.PartidosJugadores.Where(x => pids.Contains(x.PartidoId)).ToListAsync(ct));
        db.Partidos.RemoveRange(parts);
        db.Encuentros.RemoveRange(encs);
        db.Jornadas.RemoveRange(js);
    }

    private int CrearLigaGrupo(Guid cat, short? grupo, IReadOnlyList<Guid> equipos, DateOnly? inicio, int dias, int vueltas, int ind, int dob, bool padel)
    {
        var pares = RoundRobin(equipos, vueltas);
        var jornadas = new Dictionary<int, Jornada>();
        var creados = 0;
        foreach (var (num, a, b) in pares)
        {
            if (!jornadas.TryGetValue(num, out var j))
            {
                j = new Jornada { Id = Guid.NewGuid(), CategoriaId = cat, Numero = (short)num, Fase = JornadaFase.Liga, Grupo = grupo, Fecha = inicio?.AddDays((num - 1) * dias) };
                jornadas[num] = j; db.Jornadas.Add(j);
            }
            var e = new Encuentro { Id = Guid.NewGuid(), JornadaId = j.Id, LocalInscripcionId = a, VisitanteInscripcionId = b };
            db.Encuentros.Add(e);
            AnadirPartidos(e.Id, ind, dob, padel);
            creados++;
        }
        // Una liga de n equipos genera jornadas aunque alguna quede sin encuentros (descanso): las vacías se crean igual.
        var m = equipos.Count % 2 == 1 ? equipos.Count + 1 : equipos.Count;
        for (var v = 0; v < vueltas; v++)
            for (var r = 1; r <= m - 1; r++)
            {
                var num = v * (m - 1) + r;
                if (!jornadas.ContainsKey(num))
                {
                    var j = new Jornada { Id = Guid.NewGuid(), CategoriaId = cat, Numero = (short)num, Fase = JornadaFase.Liga, Grupo = grupo, Fecha = inicio?.AddDays((num - 1) * dias) };
                    jornadas[num] = j; db.Jornadas.Add(j);
                }
            }
        return creados;
    }

    private int CrearRonda(Guid cat, int numero, IReadOnlyList<Guid?> plazas, DateOnly? fecha, int ind, int dob, bool padel)
    {
        var npares = plazas.Count / 2;
        var j = new Jornada { Id = Guid.NewGuid(), CategoriaId = cat, Numero = (short)numero, Fecha = fecha, Fase = JornadaFase.Eliminatoria, Llaves = (short)npares };
        db.Jornadas.Add(j);
        var creados = 0;
        for (var k = 1; k <= npares; k++)
        {
            var a = plazas[2 * k - 2]; var b = plazas[2 * k - 1];
            if (a is null && b is null) throw NegocioException.Invalido("Cuadro no válido.");
            if (a is null || b is null)
            {
                db.Encuentros.Add(new Encuentro { Id = Guid.NewGuid(), JornadaId = j.Id, LocalInscripcionId = (a ?? b)!.Value, VisitanteInscripcionId = null, Estado = EncuentroEstado.Finalizado, PuntosLocal = 1, PuntosVisitante = 0, Llave = (short)k });
                continue;
            }
            var e = new Encuentro { Id = Guid.NewGuid(), JornadaId = j.Id, LocalInscripcionId = a.Value, VisitanteInscripcionId = b.Value, Llave = (short)k };
            db.Encuentros.Add(e);
            AnadirPartidos(e.Id, ind, dob, padel);
            creados++;
        }
        return creados;
    }

    public async Task<int> GenerarCalendarioAsync(Guid uid, Guid comp, GenerarCalendarioRequest r, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, comp, ct);
        if (c.Formato == CompeticionFormato.Eliminatoria) throw NegocioException.Invalido("La competición es de eliminatoria: genera el cuadro.");
        int dias = r.DiasEntreJornadas ?? 7, vueltas = r.Vueltas ?? 1, ind = r.Individuales ?? 2, dob = r.Dobles ?? 1, grupos = r.Grupos ?? 2;
        if (vueltas is not (1 or 2)) throw NegocioException.Invalido("Las vueltas deben ser 1 o 2.");
        ValidarPartidos(ind, dob);
        if (grupos is < 2 or > 8) throw NegocioException.Invalido("El número de grupos debe estar entre 2 y 8.");
        await ExigirSinResultadosAsync(comp, ct);
        var padel = c.Deporte == DeporteTipo.Padel;
        var creados = 0; var alguna = false;
        foreach (var cat in await db.Categorias.Where(x => x.CompeticionId == comp).OrderBy(x => x.Nombre).ToListAsync(ct))
        {
            var insc = await db.Inscripciones.Where(i => i.CategoriaId == cat.Id && i.Estado == InscripcionEstado.Aceptada).OrderBy(i => i.Fecha).ThenBy(i => i.Id).ToListAsync(ct);
            var n = insc.Count;
            if (n < 2) continue;
            alguna = true;
            await BorrarJornadasAsync(cat.Id, null, ct);
            if (c.Formato == CompeticionFormato.Mixto)
            {
                // Reparto «serpiente» por orden de inscripción; cada grupo con al menos 2 equipos.
                var g = Math.Max(Math.Min(grupos, n / 2), 1);
                for (var i = 0; i < n; i++)
                {
                    var ronda = i / g; var posg = i % g;
                    insc[i].Grupo = (short)(ronda % 2 == 0 ? posg + 1 : g - posg);
                }
                for (var gi = 1; gi <= g; gi++)
                    creados += CrearLigaGrupo(cat.Id, (short)gi, insc.Where(i => i.Grupo == gi).Select(i => i.Id).ToList(), r.Inicio, dias, vueltas, ind, dob, padel);
            }
            else
            {
                foreach (var i in insc) i.Grupo = null;
                creados += CrearLigaGrupo(cat.Id, null, insc.Select(i => i.Id).ToList(), r.Inicio, dias, vueltas, ind, dob, padel);
            }
        }
        if (!alguna) throw NegocioException.Invalido("Se necesitan al menos 2 equipos inscritos.");
        if (c.Estado is CompeticionEstado.Borrador or CompeticionEstado.InscripcionAbierta)
        {
            c.Estado = CompeticionEstado.EnCurso;
            if (avisos is not null) await avisos.CompeticionEnCursoAsync(c, uid, ct);
        }
        await db.SaveChangesAsync(ct);
        return creados;
    }

    public async Task<int> GenerarEliminatoriaAsync(Guid uid, Guid comp, GenerarEliminatoriaRequest r, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, comp, ct);
        if (c.Formato != CompeticionFormato.Eliminatoria) throw NegocioException.Invalido("La competición no es de eliminatoria.");
        int ind = r.Individuales ?? 2, dob = r.Dobles ?? 1;
        ValidarPartidos(ind, dob);
        await ExigirSinResultadosAsync(comp, ct);
        var padel = c.Deporte == DeporteTipo.Padel;
        var creados = 0; var alguna = false;
        foreach (var cat in await db.Categorias.Where(x => x.CompeticionId == comp).OrderBy(x => x.Nombre).ToListAsync(ct))
        {
            // Cabezas de serie por orden de inscripción.
            var insc = await db.Inscripciones.Where(i => i.CategoriaId == cat.Id && i.Estado == InscripcionEstado.Aceptada).OrderBy(i => i.Fecha).ThenBy(i => i.Id).ToListAsync(ct);
            if (insc.Count < 2) continue;
            alguna = true;
            await BorrarJornadasAsync(cat.Id, null, ct);
            foreach (var i in insc) i.Grupo = null;
            creados += CrearRonda(cat.Id, 1, Plazas(insc.Select(i => i.Id).ToList()), r.Inicio, ind, dob, padel);
        }
        if (!alguna) throw NegocioException.Invalido("Se necesitan al menos 2 equipos inscritos.");
        if (c.Estado is CompeticionEstado.Borrador or CompeticionEstado.InscripcionAbierta)
        {
            c.Estado = CompeticionEstado.EnCurso;
            if (avisos is not null) await avisos.CompeticionEnCursoAsync(c, uid, ct);
        }
        await db.SaveChangesAsync(ct);
        return creados;
    }

    /// <summary>Con la fase de grupos terminada, los N primeros de cada grupo juegan un cuadro.</summary>
    public async Task<int> GenerarPlayoffAsync(Guid uid, Guid comp, GenerarPlayoffRequest r, CancellationToken ct)
    {
        var c = await GestionadaAsync(uid, comp, ct);
        if (c.Formato != CompeticionFormato.Mixto) throw NegocioException.Invalido("La competición no tiene fase de grupos.");
        int clasifican = r.Clasifican ?? 2, ind = r.Individuales ?? 2, dob = r.Dobles ?? 1;
        if (clasifican is < 1 or > 8) throw NegocioException.Invalido("Clasifican entre 1 y 8 equipos por grupo.");
        ValidarPartidos(ind, dob);
        var liga = db.Encuentros.Where(e => e.Jornada.Categoria.CompeticionId == comp && e.Jornada.Fase == JornadaFase.Liga);
        if (!await liga.AnyAsync(ct)) throw NegocioException.Invalido("Primero hay que generar el calendario de la fase de grupos.");
        if (await liga.AnyAsync(e => e.Estado != EncuentroEstado.Finalizado && e.Estado != EncuentroEstado.NoPresentado, ct))
            throw NegocioException.Invalido("La fase de grupos no ha terminado.");
        if (await db.Encuentros.AnyAsync(e => e.Jornada.Categoria.CompeticionId == comp && e.Jornada.Fase == JornadaFase.Eliminatoria
                                              && e.VisitanteInscripcionId != null && e.Estado != EncuentroEstado.Programado, ct))
            throw NegocioException.Invalido("El playoff ya tiene resultados; no se puede regenerar.");
        var padel = c.Deporte == DeporteTipo.Padel;
        var tabla = await clasificador.CalcularAsync(comp, ct);
        var creados = 0; var alguna = false;
        foreach (var cat in await db.Categorias.Where(x => x.CompeticionId == comp).OrderBy(x => x.Nombre).ToListAsync(ct))
        {
            // Cabezas de serie: por posición en su grupo y, dentro de la misma posición, por grupo.
            var equipos = tabla.Where(f => f.CategoriaId == cat.Id && f.Posicion <= clasifican)
                .OrderBy(f => f.Posicion).ThenBy(f => f.Grupo ?? 0).ThenBy(f => f.Equipo, StringComparer.OrdinalIgnoreCase)
                .Select(f => f.InscripcionId).ToList();
            if (equipos.Count < 2) continue;
            alguna = true;
            await BorrarJornadasAsync(cat.Id, JornadaFase.Eliminatoria, ct);
            creados += CrearRonda(cat.Id, 1, Plazas(equipos), r.Inicio, ind, dob, padel);
        }
        if (!alguna) throw NegocioException.Invalido("No hay equipos suficientes para el playoff.");
        await db.SaveChangesAsync(ct);
        return creados;
    }

    /// <summary>Cuando todos los encuentros de la última ronda están jugados, crea la siguiente con los ganadores.</summary>
    public async Task AvanzarRondaAsync(Guid categoria, CancellationToken ct)
    {
        var j = await db.Jornadas.Where(x => x.CategoriaId == categoria && x.Fase == JornadaFase.Eliminatoria).OrderByDescending(x => x.Numero).FirstOrDefaultAsync(ct);
        if (j is null) return;
        var encs = await db.Encuentros.Where(e => e.JornadaId == j.Id).OrderBy(e => e.Llave).ToListAsync(ct);
        if (encs.Any(e => e.Estado != EncuentroEstado.Finalizado && e.Estado != EncuentroEstado.NoPresentado)) return;
        var ganadores = encs.Select(e => e.PuntosLocal > e.PuntosVisitante ? e.LocalInscripcionId : e.VisitanteInscripcionId!.Value).ToList();
        if (ganadores.Count <= 1) return;
        var referencia = await db.Encuentros.Where(e => e.Jornada.CategoriaId == categoria && e.Jornada.Fase == JornadaFase.Eliminatoria && e.VisitanteInscripcionId != null).Select(e => e.Id).FirstOrDefaultAsync(ct);
        var tipos = await db.Partidos.Where(p => p.EncuentroId == referencia).Select(p => p.Tipo).ToListAsync(ct);
        var dob = tipos.Count(t => t == PartidoTipo.Dobles); var ind = tipos.Count - dob;
        if (tipos.Count == 0) { ind = 2; dob = 1; }
        var comp = await db.Competiciones.Where(x => x.Id == db.Categorias.Where(cc => cc.Id == categoria).Select(cc => cc.CompeticionId).First()).Select(x => x.Deporte).FirstAsync(ct);
        CrearRonda(categoria, j.Numero + 1, ganadores.Select(g => (Guid?)g).ToList(), j.Fecha?.AddDays(7), ind, dob, comp == DeporteTipo.Padel);
    }
}
