using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using System.Text.RegularExpressions;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Ligas;

/// <summary>Ligas de un grupo (todos contra todos): reemplaza a <c>generar_calendario</c>, <c>registrar_resultado</c>, <c>guardar_puntos</c>, las vistas <c>v_ligas</c>, <c>v_partidos_liga</c>, <c>clasificacion</c> y las políticas RLS de liga, participante y partido. Solo el administrador del grupo gestiona la liga; cada jugador puede registrar el resultado de sus partidos pendientes.</summary>
public sealed partial class LigasService(IAppDbContext db, TimeProvider clock)
{
    private readonly Notificador avisos = new(db, clock);

    [GeneratedRegex("^[LV]+$")] private static partial Regex PuntosRx();

    // ───────── Permisos ─────────
    private Task<bool> EsMiembroAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid, ct);
    private Task<bool> EsAdminAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid && m.Rol == RolGrupo.Admin, ct);

    private async Task<Liga> LigaAsync(Guid id, CancellationToken ct) =>
        await db.Ligas.FirstOrDefaultAsync(l => l.Id == id, ct) ?? throw NegocioException.NoEncontrado("Liga no encontrada.");

    private async Task<Liga> LigaVisibleAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var l = await LigaAsync(id, ct);
        if (!await EsMiembroAsync(uid, l.GrupoId, ct)) throw NegocioException.NoEncontrado("Liga no encontrada.");
        return l;
    }

    private async Task<Liga> LigaGestionableAsync(Guid uid, Guid id, string accion, CancellationToken ct)
    {
        var l = await LigaVisibleAsync(uid, id, ct);
        if (!await EsAdminAsync(uid, l.GrupoId, ct)) throw NegocioException.Prohibido($"Solo un administrador puede {accion}.");
        return l;
    }

    private static int JugadoresPorParticipante(Modalidad m) => m == Modalidad.Individual ? 1 : 2;

    // ───────── Ligas ─────────
    public async Task<List<LigaDto>> LigasAsync(Guid uid, Guid grupo, CancellationToken ct)
    {
        if (!await EsMiembroAsync(uid, grupo, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var f = await db.Ligas.AsNoTracking().Where(l => l.GrupoId == grupo).OrderByDescending(l => l.CreatedAt)
            .Select(l => new
            {
                l.Id, l.GrupoId, l.Nombre, l.Deporte, l.Modalidad, l.Estado, l.SetsParaGanar, l.CreadoPor, l.PuntosJuego,
                Part = db.Participantes.Count(p => p.LigaId == l.Id),
                Part2 = db.Partidos.Count(p => p.LigaId == l.Id),
                Jug = db.Partidos.Count(p => p.LigaId == l.Id && p.Estado == PartidoEstado.Jugado),
            }).ToListAsync(ct);
        return f.Select(x => new LigaDto(x.Id, x.GrupoId, x.Nombre, x.Deporte.ToCodigo(), x.Modalidad.ToCodigo(), x.Estado.ToCodigo(), x.SetsParaGanar, x.Part, x.Part2, x.Jug, x.CreadoPor, x.PuntosJuego)).ToList();
    }

    public async Task<Guid> CrearAsync(Guid uid, Guid grupo, CrearLigaRequest r, CancellationToken ct)
    {
        if (!await db.Grupos.AnyAsync(g => g.Id == grupo, ct)) throw NegocioException.NoEncontrado("Grupo no encontrado.");
        if (!await EsAdminAsync(uid, grupo, ct)) throw NegocioException.Prohibido("Solo un administrador puede crear ligas.");
        var nombre = (r.Nombre ?? "").Trim();
        if (nombre.Length is < 2 or > 80) throw NegocioException.Invalido("El nombre de la liga debe tener entre 2 y 80 caracteres.");
        if (r.SetsParaGanar is < 1 or > 3) throw NegocioException.Invalido("Los sets para ganar deben ser entre 1 y 3.");
        var deporte = CodigosParse.DeCodigo<Deporte>(r.Deporte) ?? throw NegocioException.Invalido("Deporte no válido.");
        var puntosJuego = deporte == Deporte.Pickleball ? r.PuntosJuego ?? 11 : 11;
        if (puntosJuego is not (11 or 15 or 21)) throw NegocioException.Invalido("Cada juego es a 11, 15 o 21 puntos.");
        if (puntosJuego != 11 && r.SetsParaGanar != 1) throw NegocioException.Invalido("A 15 o 21 puntos el partido es a un solo juego.");
        var l = new Liga
        {
            Id = Guid.NewGuid(), GrupoId = grupo, Nombre = nombre, SetsParaGanar = r.SetsParaGanar, CreadoPor = uid,
            Deporte = deporte, PuntosJuego = puntosJuego,
            Modalidad = CodigosParse.DeCodigo<Modalidad>(r.Modalidad) ?? throw NegocioException.Invalido("Modalidad no válida."),
            CreatedAt = clock.GetUtcNow(), UpdatedAt = clock.GetUtcNow(),
        };
        db.Ligas.Add(l);
        await db.SaveChangesAsync(ct);
        return l.Id;
    }

    // ───────── Participantes ─────────
    public async Task<List<ParticipanteDto>> ParticipantesAsync(Guid uid, Guid liga, CancellationToken ct)
    {
        await LigaVisibleAsync(uid, liga, ct);
        return await db.Participantes.AsNoTracking().Where(p => p.LigaId == liga).OrderBy(p => p.CreatedAt).Select(p => new ParticipanteDto(p.Id, p.Nombre)).ToListAsync(ct);
    }

    public async Task<List<Guid>> JugadoresInscritosAsync(Guid uid, Guid liga, CancellationToken ct)
    {
        await LigaVisibleAsync(uid, liga, ct);
        return await db.ParticipantesJugadores.AsNoTracking().Where(x => x.LigaId == liga).Select(x => x.UsuarioId).ToListAsync(ct);
    }

    public async Task<Guid> AgregarParticipanteAsync(Guid uid, Guid liga, AgregarParticipanteRequest r, CancellationToken ct)
    {
        var l = await LigaGestionableAsync(uid, liga, "gestionar los participantes", ct);
        if (l.Estado != LigaEstado.Borrador) throw NegocioException.Conflicto("LIGA_EMPEZADA", "La liga ya ha empezado: no se pueden cambiar los participantes.");
        var nombre = (r.Nombre ?? "").Trim();
        if (nombre.Length is < 1 or > 60) throw NegocioException.Invalido("El nombre del participante debe tener entre 1 y 60 caracteres.");
        var usuarios = (r.Usuarios ?? []).Distinct().ToList();
        await db.ExigirJugadoresAsync(ct, usuarios.ToArray());
        var maximo = JugadoresPorParticipante(l.Modalidad);
        if (usuarios.Count > maximo) throw NegocioException.Invalido($"Este participante ya está completo ({maximo} jugador/es).");
        if (await db.Participantes.AnyAsync(p => p.LigaId == liga && p.Nombre.ToLower() == nombre.ToLower(), ct))
            throw NegocioException.Conflicto("PARTICIPANTE_DUPLICADO", "Ya hay un participante con ese nombre en la liga.");
        var miembros = await db.GruposMiembros.Where(m => m.GrupoId == l.GrupoId && usuarios.Contains(m.UsuarioId)).Select(m => m.UsuarioId).ToListAsync(ct);
        if (miembros.Count != usuarios.Count) throw NegocioException.Invalido("El jugador no pertenece al grupo.");
        if (await db.ParticipantesJugadores.AnyAsync(x => x.LigaId == liga && usuarios.Contains(x.UsuarioId), ct))
            throw NegocioException.Conflicto("JUGADOR_YA_INSCRITO", "Alguno de los jugadores ya juega en otro participante de esta liga.");
        var p = new Participante { Id = Guid.NewGuid(), LigaId = liga, Nombre = nombre, CreatedAt = clock.GetUtcNow() };
        db.Participantes.Add(p);
        foreach (var u in usuarios) db.ParticipantesJugadores.Add(new ParticipanteJugador { ParticipanteId = p.Id, LigaId = liga, UsuarioId = u });
        await db.SaveChangesAsync(ct);
        return p.Id;
    }

    public async Task QuitarParticipanteAsync(Guid uid, Guid participante, CancellationToken ct)
    {
        var p = await db.Participantes.FirstOrDefaultAsync(x => x.Id == participante, ct) ?? throw NegocioException.NoEncontrado("Participante no encontrado.");
        await LigaGestionableAsync(uid, p.LigaId, "gestionar los participantes", ct);
        if (await db.Partidos.AnyAsync(x => x.LocalId == participante || x.VisitanteId == participante, ct))
            throw NegocioException.Conflicto("PARTICIPANTE_CON_PARTIDOS", "El participante tiene partidos y no se puede quitar.");
        db.ParticipantesJugadores.RemoveRange(await db.ParticipantesJugadores.Where(x => x.ParticipanteId == participante).ToListAsync(ct));
        db.Participantes.Remove(p);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Calendario ─────────
    /// <summary>Todos contra todos (método del círculo, el primero fijo); alterna la localía del participante fijo.</summary>
    public async Task<int> GenerarCalendarioAsync(Guid uid, Guid liga, CancellationToken ct)
    {
        var l = await LigaGestionableAsync(uid, liga, "generar el calendario", ct);
        if (l.Estado != LigaEstado.Borrador) throw NegocioException.Conflicto("LIGA_EMPEZADA", "La liga ya está en marcha.");
        var ps = await db.Participantes.Where(p => p.LigaId == liga).OrderBy(p => p.CreatedAt).ThenBy(p => p.Id)
            .Select(p => new { p.Id, N = p.Jugadores.Count }).ToListAsync(ct);
        var necesarios = JugadoresPorParticipante(l.Modalidad);
        if (ps.Any(p => p.N != necesarios)) throw NegocioException.Conflicto("PARTICIPANTES_INCOMPLETOS", "Todos los participantes deben tener sus jugadores completos.");
        if (ps.Count < 2) throw NegocioException.Conflicto("POCOS_PARTICIPANTES", "Hacen falta al menos 2 participantes.");

        var arr = ps.Select(p => (Guid?)p.Id).ToList();
        if (arr.Count % 2 == 1) arr.Add(null);
        var n = arr.Count; var cnt = 0;
        for (var r = 1; r <= n - 1; r++)
        {
            for (var i = 1; i <= n / 2; i++)
            {
                var a = arr[i - 1]; var b = arr[n - i];
                if (a is null || b is null) continue;
                var (loc, vis) = i == 1 && r % 2 == 0 ? (b.Value, a.Value) : (a.Value, b.Value);
                db.Partidos.Add(new Partido { Id = Guid.NewGuid(), LigaId = liga, Ronda = r, LocalId = loc, VisitanteId = vis, Estado = PartidoEstado.Programado, CreatedAt = clock.GetUtcNow(), UpdatedAt = clock.GetUtcNow() });
                cnt++;
            }
            arr = [arr[0], arr[n - 1], .. arr.Skip(1).Take(n - 2)];
        }
        l.Estado = LigaEstado.EnCurso;
        await db.SaveChangesAsync(ct);
        return cnt;
    }

    public async Task<Guid> CrearPartidoAsync(Guid uid, Guid liga, CrearPartidoRequest r, CancellationToken ct)
    {
        var l = await LigaGestionableAsync(uid, liga, "crear partidos", ct);
        if (r.LocalId == r.VisitanteId) throw NegocioException.Invalido("Elige dos participantes distintos.");
        if (l.Estado != LigaEstado.EnCurso) throw NegocioException.Conflicto("LIGA_NO_EN_CURSO", "La liga no está en curso.");
        var ids = await db.Participantes.Where(p => p.LigaId == liga && (p.Id == r.LocalId || p.Id == r.VisitanteId)).Select(p => p.Id).ToListAsync(ct);
        if (ids.Count != 2) throw NegocioException.Invalido("Los participantes no pertenecen a esta liga.");
        var lugar = string.IsNullOrWhiteSpace(r.Lugar) ? null : r.Lugar.Trim();
        if (lugar is { Length: > 200 }) throw NegocioException.Invalido("El lugar es demasiado largo.");
        var ronda = await db.Partidos.Where(p => p.LigaId == liga).Select(p => (int?)p.Ronda).MaxAsync(ct) ?? 1;
        var pa = new Partido
        {
            Id = Guid.NewGuid(), LigaId = liga, Ronda = ronda, LocalId = r.LocalId, VisitanteId = r.VisitanteId, FechaHora = r.FechaHora, Lugar = lugar,
            Estado = r.FechaHora is null ? PartidoEstado.Propuesto : PartidoEstado.Programado, CreatedAt = clock.GetUtcNow(), UpdatedAt = clock.GetUtcNow(),
        };
        db.Partidos.Add(pa);
        await db.SaveChangesAsync(ct);
        return pa.Id;
    }

    // ───────── Consulta ─────────
    private static string FormatoSets(IEnumerable<SetPartido> sets) => string.Join(' ', sets.OrderBy(s => s.Numero)
        .Select(s => $"{s.JuegosLocal}-{s.JuegosVisitante}" + (s.TiebreakLocal is { } a && s.TiebreakVisitante is { } b ? $" ({a}-{b})" : "")));

    public async Task<List<PartidoLigaDto>> PartidosAsync(Guid uid, Guid liga, CancellationToken ct)
    {
        await LigaVisibleAsync(uid, liga, ct);
        var f = await db.Partidos.AsNoTracking().Where(p => p.LigaId == liga).OrderBy(p => p.Ronda).ThenBy(p => p.CreatedAt)
            .Select(p => new { p.Id, p.Ronda, p.LocalId, LN = p.Local.Nombre, p.VisitanteId, VN = p.Visitante.Nombre, p.Estado, p.Ganador, p.FechaHora, p.Lugar, p.Sets, p.Incidencia, p.IncidenciaJustificada }).ToListAsync(ct);
        return f.Select(x => new PartidoLigaDto(x.Id, x.Ronda, x.LocalId, x.LN, x.VisitanteId, x.VN, x.Estado.ToCodigo(), x.Ganador?.ToCodigo(),
            x.Sets.Count == 0 ? null : FormatoSets(x.Sets), x.FechaHora, x.Lugar, x.Incidencia?.ToCodigo(), x.IncidenciaJustificada)).ToList();
    }

    /// <summary>Puntos, diferencia de sets y de juegos; a igualdad, por nombre. En pickleball, las reglas del <see cref="ReglasPickleball"/>.</summary>
    public async Task<List<FilaClasificacionDto>> ClasificacionAsync(Guid uid, Guid liga, CancellationToken ct)
    {
        var l = await LigaVisibleAsync(uid, liga, ct);
        if (l.Deporte == Deporte.Pickleball) return await ClasificacionPickleballAsync(l, ct);
        var ps = await db.Participantes.AsNoTracking().Where(p => p.LigaId == liga).ToListAsync(ct);
        var jugados = await db.Partidos.AsNoTracking().Where(p => p.LigaId == liga && p.Ganador != null).Select(p => new { p.LocalId, p.VisitanteId, p.Ganador, p.Sets }).ToListAsync(ct);
        var filas = ps.ToDictionary(p => p.Id, p => new int[7]); // pj pg pp sf sc jf jc
        foreach (var m in jugados)
        {
            var sl = m.Sets.Count(s => s.JuegosLocal > s.JuegosVisitante); var sv = m.Sets.Count(s => s.JuegosLocal < s.JuegosVisitante);
            var jl = m.Sets.Sum(s => s.JuegosLocal); var jv = m.Sets.Sum(s => s.JuegosVisitante);
            foreach (var (id, gana, sf, sc, jf, jc) in new[] { (m.LocalId, m.Ganador == Lado.Local, sl, sv, jl, jv), (m.VisitanteId, m.Ganador == Lado.Visitante, sv, sl, jv, jl) })
            {
                if (!filas.TryGetValue(id, out var f)) continue;
                f[0]++; if (gana) f[1]++; else f[2]++;
                f[3] += sf; f[4] += sc; f[5] += jf; f[6] += jc;
            }
        }
        return ps.Select(p => { var f = filas[p.Id]; return new FilaClasificacionDto(p.Id, p.Nombre, f[0], f[1], f[2], f[3], f[4], f[3] - f[4], f[5], f[6], f[5] - f[6], f[1] * l.PuntosVictoria); })
            .OrderByDescending(x => x.Puntos).ThenByDescending(x => x.DifSets).ThenByDescending(x => x.DifJuegos).ThenBy(x => x.Nombre, StringComparer.CurrentCultureIgnoreCase).ToList();
    }

    private async Task<List<FilaClasificacionDto>> ClasificacionPickleballAsync(Liga l, CancellationToken ct)
    {
        var ps = await db.Participantes.AsNoTracking().Where(p => p.LigaId == l.Id).ToListAsync(ct);
        var jugados = await db.Partidos.AsNoTracking().Where(p => p.LigaId == l.Id && p.Ganador != null)
            .Select(p => new { p.LocalId, p.VisitanteId, p.Ganador, p.Incidencia, p.IncidenciaJustificada, p.Sets }).ToListAsync(ct);
        var partidos = jugados.Select(p => new ReglasPickleball.Partido(p.LocalId, p.VisitanteId, p.Ganador!.Value, p.Incidencia, p.IncidenciaJustificada,
            p.Sets.OrderBy(s => s.Numero).Select(s => (s.JuegosLocal, s.JuegosVisitante)).ToList())).ToList();
        return ReglasPickleball.Clasificar(ps.Select(p => (p.Id, p.Nombre)).ToList(), partidos, l.SetsParaGanar, l.PuntosJuego);
    }

    // ───────── Resultados ─────────
    private async Task<bool> JuegaEnAsync(Guid uid, Partido p, CancellationToken ct) =>
        await db.ParticipantesJugadores.AnyAsync(x => x.UsuarioId == uid && (x.ParticipanteId == p.LocalId || x.ParticipanteId == p.VisitanteId), ct);

    public async Task<string> RegistrarResultadoAsync(Guid uid, Guid partido, RegistrarResultadoRequest r, CancellationToken ct)
    {
        var pa = await db.Partidos.Include(x => x.Sets).FirstOrDefaultAsync(x => x.Id == partido, ct) ?? throw NegocioException.NoEncontrado("Partido no encontrado.");
        var l = await LigaVisibleAsync(uid, pa.LigaId, ct);
        var admin = await EsAdminAsync(uid, l.GrupoId, ct);
        if (!(admin || (await JuegaEnAsync(uid, pa, ct) && pa.Estado is PartidoEstado.Propuesto or PartidoEstado.Programado)))
            throw NegocioException.Prohibido("No puedes registrar el resultado de este partido.");
        if (l.Estado != LigaEstado.EnCurso) throw NegocioException.Conflicto("LIGA_NO_EN_CURSO", "La liga no está en curso.");
        var sets = r.Sets ?? [];
        Incidencia? incidencia = null;
        Lado ganador;
        if (string.IsNullOrWhiteSpace(r.Incidencia)) ganador = ReglasSets.Validar(sets, l.SetsParaGanar);
        else
        {
            if (l.Deporte != Deporte.Pickleball) throw NegocioException.Invalido("Las incidencias solo se registran en ligas de pickleball.");
            incidencia = CodigosParse.DeCodigo<Incidencia>(r.Incidencia) ?? throw NegocioException.Invalido("Incidencia no válida.");
            var ausente = CodigosParse.DeCodigo<Lado>(r.Ausente) ?? throw NegocioException.Invalido("Indica quién no se presentó o abandonó.");
            ReglasPickleball.ValidarParcial(sets, l.SetsParaGanar, incidencia.Value);
            ganador = ausente == Lado.Local ? Lado.Visitante : Lado.Local;
        }

        db.SetsPartido.RemoveRange(pa.Sets);
        pa.Sets.Clear();
        for (var i = 0; i < sets.Count; i++)
            pa.Sets.Add(new SetPartido { PartidoId = pa.Id, Numero = i + 1, JuegosLocal = sets[i].Local, JuegosVisitante = sets[i].Visitante, TiebreakLocal = sets[i].TbLocal, TiebreakVisitante = sets[i].TbVisitante });
        pa.Estado = PartidoEstado.Jugado;
        pa.Ganador = ganador;
        pa.Incidencia = incidencia;
        pa.IncidenciaJustificada = incidencia is not null && r.Justificada;
        pa.ResultadoAt = clock.GetUtcNow();
        // Un resultado nuevo invalida los puntos que se guardaron con el anterior.
        db.ResultadosPuntos.RemoveRange(await db.ResultadosPuntos.Where(x => x.PartidoId == pa.Id).ToListAsync(ct));
        await Amistosos.ResultadosCompartidos.AlRegistrarResultadoAsync(db, uid, null, pa.Id, await JuegaEnAsync(uid, pa, ct), clock.GetUtcNow(), ct);
        await avisos.AvisarAAsync(await avisos.JugadoresDePartidoAsync(pa, ct), Notificador.Tipos.ResultadoPorConfirmar, "Resultado por confirmar",
            "Se ha registrado el resultado de un partido de liga. Confírmalo.", new Dictionary<string, object?> { ["ruta"] = "partido", ["partido_id"] = pa.Id, ["liga_id"] = pa.LigaId }, uid, ct);
        await db.SaveChangesAsync(ct);
        return pa.Ganador.Value.ToCodigo();
    }

    /// <summary>Guarda la secuencia punto a punto (L/V) de un partido ya jugado, para las estadísticas.</summary>
    public async Task GuardarPuntosAsync(Guid uid, Guid partido, string? puntos, CancellationToken ct)
    {
        var pa = await db.Partidos.FirstOrDefaultAsync(x => x.Id == partido, ct) ?? throw NegocioException.NoEncontrado("Partido no encontrado.");
        var l = await LigaVisibleAsync(uid, pa.LigaId, ct);
        if (puntos is null || !PuntosRx().IsMatch(puntos) || puntos.Length is < 4 or > 800) throw NegocioException.Invalido("Formato de puntos no válido.");
        if (pa.Estado != PartidoEstado.Jugado) throw NegocioException.Conflicto("SIN_RESULTADO", "El partido aún no tiene resultado.");
        if (!(await JuegaEnAsync(uid, pa, ct) || await EsAdminAsync(uid, l.GrupoId, ct))) throw NegocioException.Prohibido("No puedes guardar los puntos de este partido.");
        var pv = puntos.Count(c => c == 'V'); var pl = puntos.Length - pv;
        var fila = await db.ResultadosPuntos.FirstOrDefaultAsync(x => x.PartidoId == partido, ct);
        if (fila is null) db.ResultadosPuntos.Add(fila = new ResultadoPuntos { PartidoId = partido });
        (fila.Puntos, fila.PuntosLocal, fila.PuntosVisitante, fila.RegistradoPor, fila.CreatedAt) = (puntos, pl, pv, uid, clock.GetUtcNow());
        await db.SaveChangesAsync(ct);
    }
}
