using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Ligas;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Calendario;

/// <summary>Encuentros de una liga: consulta, programación, resultados, cierre de la liga y clasificación.</summary>
public sealed class EncuentrosService(IAppDbContext db, LigasService ligas, Acceso acceso, CalendarioService calendario, Clasificador clasificador, TimeProvider clock, Notificaciones.Notificador? avisos = null)
{
    // ───────── Consultas (exigen poder ver la liga) ─────────
    private async Task ExigirVeAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        if (!await ligas.VeAsync(uid, comp, ct)) throw NegocioException.Prohibido();
    }

    public async Task<List<EncuentroDto>> EncuentrosAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        await ExigirVeAsync(uid, comp, ct);
        var f = await db.Encuentros.AsNoTracking()
            .Where(e => e.Jornada.Categoria.CompeticionId == comp && e.VisitanteInscripcionId != null)
            .Select(e => new
            {
                e.Id, CatId = e.Jornada.CategoriaId, Cat = e.Jornada.Categoria.Nombre, e.Jornada.Numero, JFecha = e.Jornada.Fecha, e.FechaHora, e.Estado,
                LId = e.LocalInscripcion.EquipoId, L = e.LocalInscripcion.Equipo.Nombre,
                VId = e.VisitanteInscripcion!.EquipoId, V = e.VisitanteInscripcion.Equipo.Nombre,
                e.PuntosLocal, e.PuntosVisitante, e.Jornada.Fase, e.Jornada.Grupo, e.Jornada.Llaves, e.Llave, e.Sede, e.PistaTexto,
            }).ToListAsync(ct);
        return f.OrderBy(x => x.Numero).ThenBy(x => x.L, StringComparer.OrdinalIgnoreCase).Select(x =>
        {
            var jugado = x.Estado is EncuentroEstado.Finalizado or EncuentroEstado.NoPresentado;
            return new EncuentroDto(x.Id, comp, x.CatId, x.Numero, x.JFecha, x.FechaHora, x.Estado.ToCodigo().ToLowerInvariant(), x.LId, x.L, x.VId, x.V,
                jugado ? x.PuntosLocal : null, jugado ? x.PuntosVisitante : null,
                x.Estado == EncuentroEstado.NoPresentado ? (x.PuntosLocal < x.PuntosVisitante ? "local" : "visitante") : null,
                x.Cat, x.Fase.ToCodigo().ToLowerInvariant(), x.Grupo, x.Llaves, x.Llave, x.Sede, x.PistaTexto);
        }).ToList();
    }

    public async Task<List<DescansoDto>> DescansosAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        await ExigirVeAsync(uid, comp, ct);
        var jornadas = await db.Jornadas.AsNoTracking().Where(j => j.Categoria.CompeticionId == comp && j.Fase == JornadaFase.Liga)
            .Select(j => new { j.Id, j.CategoriaId, j.Numero, j.Grupo, Cat = j.Categoria.Nombre }).ToListAsync(ct);
        var insc = await db.Inscripciones.AsNoTracking().Where(i => i.Categoria.CompeticionId == comp && i.Estado == InscripcionEstado.Aceptada)
            .Select(i => new { i.Id, i.CategoriaId, i.Grupo, i.EquipoId, Equipo = i.Equipo.Nombre }).ToListAsync(ct);
        var jugando = await db.Encuentros.AsNoTracking().Where(e => e.Jornada.Categoria.CompeticionId == comp && e.Jornada.Fase == JornadaFase.Liga)
            .Select(e => new { e.JornadaId, e.LocalInscripcionId, e.VisitanteInscripcionId }).ToListAsync(ct);
        var res = new List<DescansoDto>();
        foreach (var j in jornadas.OrderBy(x => x.Numero))
            foreach (var i in insc.Where(i => i.CategoriaId == j.CategoriaId && i.Grupo == j.Grupo))
                if (!jugando.Any(e => e.JornadaId == j.Id && (e.LocalInscripcionId == i.Id || e.VisitanteInscripcionId == i.Id)))
                    res.Add(new DescansoDto(comp, j.Numero, i.EquipoId, i.Equipo, j.Cat, null));
        return res;
    }

    /// <summary>Equipos que pasan directamente de ronda en una eliminatoria.</summary>
    public async Task<List<DescansoDto>> PasanDirectoAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        await ExigirVeAsync(uid, comp, ct);
        var f = await db.Encuentros.AsNoTracking().Where(e => e.Jornada.Categoria.CompeticionId == comp && e.VisitanteInscripcionId == null)
            .Select(e => new { e.Jornada.Numero, EqId = e.LocalInscripcion.EquipoId, Eq = e.LocalInscripcion.Equipo.Nombre, Cat = e.Jornada.Categoria.Nombre, e.Llave }).ToListAsync(ct);
        return f.OrderBy(x => x.Numero).Select(x => new DescansoDto(comp, x.Numero, x.EqId, x.Eq, x.Cat, x.Llave)).ToList();
    }

    public async Task<List<FilaClasificacionDto>> ClasificacionAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        await ExigirVeAsync(uid, comp, ct);
        return (await clasificador.CalcularAsync(comp, ct)).OrderBy(f => f.CategoriaId).ThenBy(f => f.Grupo ?? 0).ThenBy(f => f.Posicion).ToList();
    }

    public async Task<DetalleEncuentroDto> DetalleAsync(Guid uid, Guid encuentroId, CancellationToken ct)
    {
        var e = await db.Encuentros.AsNoTracking().Include(x => x.Jornada).ThenInclude(j => j.Categoria).FirstOrDefaultAsync(x => x.Id == encuentroId, ct)
                ?? throw NegocioException.NoEncontrado("Encuentro no encontrado.");
        await ExigirVeAsync(uid, e.Jornada.Categoria.CompeticionId, ct);
        var partidos = await db.Partidos.AsNoTracking().Where(p => p.EncuentroId == encuentroId).OrderBy(p => p.Orden).ToListAsync(ct);
        var ids = partidos.Select(p => p.Id).ToList();
        var sets = await db.SetsPartido.AsNoTracking().Where(s => ids.Contains(s.PartidoId)).ToListAsync(ct);
        var jug = await db.PartidosJugadores.AsNoTracking().Where(x => ids.Contains(x.PartidoId))
            .Select(x => new { x.PartidoId, x.Lado, x.JugadorId, x.Jugador.Nombre, x.Jugador.Apellidos }).ToListAsync(ct);
        string Mostrado(string n, string? a) => string.IsNullOrWhiteSpace(a) ? n.Trim() : $"{n.Trim()} {char.ToUpperInvariant(a.Trim()[0])}.";
        var inc = e.Estado == EncuentroEstado.NoPresentado ? (e.PuntosLocal < e.PuntosVisitante ? "local" : "visitante") : null;
        return new DetalleEncuentroDto(inc, partidos.Select(p => new PartidoDetalleDto(p.Orden, p.Tipo.ToCodigo().ToLowerInvariant(),
            jug.Where(j => j.PartidoId == p.Id).Select(j => new JugadorPartidoDto(j.Lado.ToCodigo().ToLowerInvariant(), j.JugadorId, Mostrado(j.Nombre, j.Apellidos))).ToList(),
            sets.Where(s => s.PartidoId == p.Id).OrderBy(s => s.Numero).Select(s => new[] { (int)s.JuegosLocal, (int)s.JuegosVisitante }).ToList())).ToList());
    }

    // ───────── Programación ─────────
    private async Task<(Encuentro E, Competicion C)> EditableAsync(Guid uid, Guid encuentroId, CancellationToken ct)
    {
        var e = await db.Encuentros.Include(x => x.Jornada).ThenInclude(j => j.Categoria).FirstOrDefaultAsync(x => x.Id == encuentroId, ct)
                ?? throw NegocioException.NoEncontrado("Encuentro no encontrado.");
        var c = await db.Competiciones.FirstAsync(x => x.Id == e.Jornada.Categoria.CompeticionId, ct);
        if (!await ligas.GestionaCompAsync(uid, c, ct)) throw NegocioException.Prohibido("Sin permiso para programar los partidos de esta liga.");
        if (e.VisitanteInscripcionId is null) throw NegocioException.Invalido("El pase directo del cuadro no se programa.");
        if (c.Estado is CompeticionEstado.Cancelada or CompeticionEstado.Finalizada) throw NegocioException.Invalido("La liga está cerrada: no se puede programar.");
        if (e.Estado is EncuentroEstado.Finalizado or EncuentroEstado.NoPresentado) throw NegocioException.Invalido("El partido ya se ha jugado.");
        return (e, c);
    }

    public async Task ProgramarAsync(Guid uid, Guid encuentroId, ProgramarRequest r, CancellationToken ct)
    {
        var (e, _) = await EditableAsync(uid, encuentroId, ct);
        EncuentroEstado? estado = null;
        if (!string.IsNullOrWhiteSpace(r.Estado))
        {
            estado = CodigosParse.DeCodigo<EncuentroEstado>(r.Estado);
            if (estado is not (EncuentroEstado.Programado or EncuentroEstado.Aplazado or EncuentroEstado.Suspendido))
                throw NegocioException.Invalido("Estado no permitido: el resultado se registra aparte.");
        }
        var antes = (e.FechaHora, e.Sede, e.PistaTexto, e.Estado);
        e.FechaHora = r.FechaHora;
        e.Sede = Recorta(r.Sede, 120); e.PistaTexto = Recorta(r.Pista, 60);
        if (estado is { } s) e.Estado = s;
        e.UpdatedAt = clock.GetUtcNow();
        await AvisarProgramacionAsync(e, antes, uid, ct);
        await db.SaveChangesAsync(ct);
    }

    public async Task CambiarEstadoAsync(Guid uid, Guid encuentroId, string estado, CancellationToken ct)
    {
        var s = CodigosParse.DeCodigo<EncuentroEstado>(estado);
        if (s is not (EncuentroEstado.Programado or EncuentroEstado.Aplazado or EncuentroEstado.Suspendido))
            throw NegocioException.Invalido("Estado no permitido: el resultado se registra con el resultado.");
        var (e, _) = await EditableAsync(uid, encuentroId, ct);
        var antes = (e.FechaHora, e.Sede, e.PistaTexto, e.Estado);
        e.Estado = s.Value; e.UpdatedAt = clock.GetUtcNow();
        await AvisarProgramacionAsync(e, antes, uid, ct);
        await db.SaveChangesAsync(ct);
    }

    private static string? Recorta(string? s, int max) { var t = s?.Trim(); return string.IsNullOrEmpty(t) ? null : t[..Math.Min(t.Length, max)]; }

    // ───────── Avisos a los equipos ─────────
    private async Task<(Guid LocalEq, string LocalNom, Guid VisitEq, string VisitNom)> EquiposDeAsync(Encuentro e, CancellationToken ct)
    {
        var ids = new[] { e.LocalInscripcionId, e.VisitanteInscripcionId!.Value };
        var f = await db.Inscripciones.AsNoTracking().Where(i => ids.Contains(i.Id)).Select(i => new { i.Id, i.EquipoId, i.Equipo.Nombre }).ToListAsync(ct);
        var l = f.First(x => x.Id == e.LocalInscripcionId); var v = f.First(x => x.Id == e.VisitanteInscripcionId);
        return (l.EquipoId, l.Nombre, v.EquipoId, v.Nombre);
    }

    private async Task AvisarResultadoAsync(Encuentro e, (EncuentroEstado Estado, short Local, short Visit) antes, Guid uid, CancellationToken ct)
    {
        if (avisos is null) return;
        if (e.Estado is not (EncuentroEstado.Finalizado or EncuentroEstado.NoPresentado)) return;
        if (antes.Estado == e.Estado && antes.Local == e.PuntosLocal && antes.Visit == e.PuntosVisitante) return;
        var q = await EquiposDeAsync(e, ct);
        await avisos.AvisarEquiposAsync([q.LocalEq, q.VisitEq], Notificaciones.Notificador.Tipos.Resultado,
            e.Estado == EncuentroEstado.NoPresentado ? "Encuentro: no presentado" : "Resultado registrado",
            $"{q.LocalNom} {e.PuntosLocal} - {e.PuntosVisitante} {q.VisitNom}",
            new Dictionary<string, object?> { ["ruta"] = "encuentro", ["encuentro_id"] = e.Id }, uid, ct);
    }

    private async Task AvisarProgramacionAsync(Encuentro e, (DateTimeOffset? Fecha, string? Sede, string? Pista, EncuentroEstado Estado) antes, Guid uid, CancellationToken ct)
    {
        if (avisos is null || e.VisitanteInscripcionId is null) return;
        if (antes.Fecha == e.FechaHora && antes.Sede == e.Sede && antes.Pista == e.PistaTexto && antes.Estado == e.Estado) return;
        var q = await EquiposDeAsync(e, ct);
        var cuando = e.FechaHora is { } f ? Notificaciones.Notificador.Cuando(f) : null;
        var lugar = string.Join(" · ", new[] { e.Sede, e.PistaTexto }.Where(x => !string.IsNullOrEmpty(x)));
        string titulo, cuerpo;
        if (e.Estado == EncuentroEstado.Aplazado)
        {
            titulo = "Partido aplazado";
            cuerpo = $"{q.LocalNom} - {q.VisitNom} se ha aplazado." + (cuando is not null ? $" Nueva fecha: {cuando}." : " Se avisará de la nueva fecha.");
        }
        else if (e.Estado == EncuentroEstado.Suspendido) { titulo = "Partido suspendido"; cuerpo = $"{q.LocalNom} - {q.VisitNom} se ha suspendido."; }
        else if (cuando is null && lugar.Length == 0) return; // se ha quitado la programación: nada que comunicar
        else
        {
            titulo = antes.Fecha is null ? "Partido programado" : "Partido reprogramado";
            cuerpo = $"{q.LocalNom} - {q.VisitNom}: {cuando ?? "fecha por confirmar"}{(lugar.Length > 0 ? " · " + lugar : "")}.";
        }
        await avisos.AvisarEquiposAsync([q.LocalEq, q.VisitEq], Notificaciones.Notificador.Tipos.Programacion, titulo, cuerpo,
            new Dictionary<string, object?> { ["ruta"] = "encuentro", ["encuentro_id"] = e.Id }, uid, ct);
    }

    // ───────── Cierre ─────────
    public async Task FinalizarAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        var c = await Gestionada(uid, comp, ct);
        if (c.Estado != CompeticionEstado.EnCurso) throw NegocioException.Invalido("Solo se puede finalizar una liga en curso.");
        c.Estado = CompeticionEstado.Finalizada; c.UpdatedAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    public async Task ReabrirAsync(Guid uid, Guid comp, CancellationToken ct)
    {
        var c = await Gestionada(uid, comp, ct);
        if (c.Estado != CompeticionEstado.Finalizada) throw NegocioException.Invalido("Solo se puede reabrir una liga finalizada.");
        c.Estado = CompeticionEstado.EnCurso; c.UpdatedAt = clock.GetUtcNow();
        if (avisos is not null) await avisos.CompeticionEnCursoAsync(c, uid, ct);
        await db.SaveChangesAsync(ct);
    }

    private async Task<Competicion> Gestionada(Guid uid, Guid comp, CancellationToken ct)
    {
        var c = await db.Competiciones.FirstOrDefaultAsync(x => x.Id == comp, ct) ?? throw NegocioException.NoEncontrado("Competición no encontrada.");
        if (!await ligas.GestionaCompAsync(uid, c, ct)) throw NegocioException.Prohibido("Sin permiso para gestionar esta liga.");
        return c;
    }

    // ───────── Resultados ─────────
    public async Task RegistrarResultadoAsync(Guid uid, Guid encuentroId, ResultadoRequest r, CancellationToken ct)
    {
        var e = await db.Encuentros.Include(x => x.Jornada).ThenInclude(j => j.Categoria).Include(x => x.LocalInscripcion).Include(x => x.VisitanteInscripcion)
                    .FirstOrDefaultAsync(x => x.Id == encuentroId, ct) ?? throw NegocioException.NoEncontrado("Encuentro no encontrado.");
        if (e.VisitanteInscripcion is null) throw NegocioException.Invalido("El encuentro es un pase directo del cuadro: no tiene resultado.");
        var comp = e.Jornada.Categoria.CompeticionId;
        var c = await db.Competiciones.FirstAsync(x => x.Id == comp, ct);
        var gestiona = await ligas.GestionaCompAsync(uid, c, ct);
        var eqL = e.LocalInscripcion.EquipoId; var eqV = e.VisitanteInscripcion.EquipoId;
        if (!(gestiona || await acceso.EntrenaEquipoAsync(uid, eqL, ct) || await acceso.EntrenaEquipoAsync(uid, eqV, ct)))
            throw NegocioException.Prohibido("Sin permiso para registrar el resultado.");
        if (c.Estado == CompeticionEstado.Cancelada) throw NegocioException.Invalido("La competición está cancelada.");
        var yaJugado = e.Estado is EncuentroEstado.Finalizado or EncuentroEstado.NoPresentado;
        if (yaJugado && !gestiona) throw NegocioException.Invalido("El resultado ya está registrado; solicita una corrección a la organización.");

        Guid? previo = yaJugado ? (e.PuntosLocal > e.PuntosVisitante ? e.LocalInscripcionId : e.VisitanteInscripcionId) : null;
        var antesResultado = (e.Estado, e.PuntosLocal, e.PuntosVisitante);
        await EscribirAsync(e, c, r, ct);

        if (e.Jornada.Fase == JornadaFase.Eliminatoria)
        {
            if (e.PuntosLocal == e.PuntosVisitante) throw NegocioException.Invalido("En eliminatoria no puede haber empate: se necesita un ganador.");
            var nuevo = e.PuntosLocal > e.PuntosVisitante ? e.LocalInscripcionId : e.VisitanteInscripcionId;
            if (previo is not null && previo != nuevo && await db.Jornadas.AnyAsync(j => j.CategoriaId == e.Jornada.CategoriaId && j.Fase == JornadaFase.Eliminatoria && j.Numero > e.Jornada.Numero, ct))
                throw NegocioException.Invalido("La siguiente ronda ya está generada: no se puede cambiar el ganador.");
            await db.SaveChangesAsync(ct);
            await calendario.AvanzarRondaAsync(e.Jornada.CategoriaId, ct);
        }
        await AvisarResultadoAsync(e, antesResultado, uid, ct);
        if (c.Estado is CompeticionEstado.Borrador or CompeticionEstado.InscripcionAbierta)
        {
            c.Estado = CompeticionEstado.EnCurso;
            if (avisos is not null) await avisos.CompeticionEnCursoAsync(c, uid, ct);
        }
        await db.SaveChangesAsync(ct);

        // Cierre automático: todo jugado y, en un MIXTO, con el playoff ya generado.
        var pendiente = await db.Encuentros.AnyAsync(x => x.Jornada.Categoria.CompeticionId == comp && x.Estado != EncuentroEstado.Finalizado && x.Estado != EncuentroEstado.NoPresentado, ct);
        if (!pendiente && (c.Formato != CompeticionFormato.Mixto || await db.Jornadas.AnyAsync(j => j.Categoria.CompeticionId == comp && j.Fase == JornadaFase.Eliminatoria, ct))
            && c.Estado == CompeticionEstado.EnCurso)
        {
            c.Estado = CompeticionEstado.Finalizada;
            await db.SaveChangesAsync(ct);
        }
    }

    private async Task EscribirAsync(Encuentro e, Competicion c, ResultadoRequest r, CancellationToken ct)
    {
        var inc = string.IsNullOrWhiteSpace(r.Incomparecencia) ? null : r.Incomparecencia.Trim();
        if (inc is not null and not ("local" or "visitante")) throw NegocioException.Invalido("Incomparecencia no válida.");

        var partidos = await db.Partidos.Where(p => p.EncuentroId == e.Id).ToListAsync(ct);
        var pids = partidos.Select(p => p.Id).ToList();
        db.SetsPartido.RemoveRange(await db.SetsPartido.Where(s => pids.Contains(s.PartidoId)).ToListAsync(ct));
        db.PartidosJugadores.RemoveRange(await db.PartidosJugadores.Where(x => pids.Contains(x.PartidoId)).ToListAsync(ct));
        foreach (var p in partidos) p.LadoGanador = null;

        if (inc is not null)
        {
            e.Estado = EncuentroEstado.NoPresentado;
            e.PuntosLocal = (short)(inc == "local" ? 0 : partidos.Count);
            e.PuntosVisitante = (short)(inc == "visitante" ? 0 : partidos.Count);
            e.UpdatedAt = clock.GetUtcNow();
            return;
        }

        var miembrosL = await db.EquiposMiembros.Where(m => m.EquipoId == e.LocalInscripcion.EquipoId).Select(m => m.JugadorId).ToListAsync(ct);
        var miembrosV = await db.EquiposMiembros.Where(m => m.EquipoId == e.VisitanteInscripcion!.EquipoId).Select(m => m.JugadorId).ToListAsync(ct);
        int totalSets = 0, wl = 0, wv = 0;
        foreach (var pr in r.Partidos ?? [])
        {
            var pa = partidos.FirstOrDefault(p => p.Orden == pr.Orden) ?? throw NegocioException.Invalido($"El partido {pr.Orden} no existe en el encuentro.");
            var esperados = pa.Tipo == PartidoTipo.Dobles ? 2 : 1;
            foreach (var (lado, ids, miembros) in new[] { (LadoTipo.Local, pr.Local, miembrosL), (LadoTipo.Visitante, pr.Visitante, miembrosV) })
            {
                var lista = ids ?? [];
                if (lista.Count > esperados) throw NegocioException.Invalido($"Demasiados jugadores en el partido {pa.Orden}.");
                foreach (var jid in lista)
                {
                    if (!miembros.Contains(jid)) throw NegocioException.Invalido($"El jugador {jid} no pertenece al equipo {lado.ToCodigo().ToLowerInvariant()}.");
                    db.PartidosJugadores.Add(new PartidoJugador { PartidoId = pa.Id, JugadorId = jid, Lado = lado });
                }
            }
            var listaSets = new List<(int L, int V)>();
            foreach (var s in pr.Sets ?? [])
            {
                if (s is not { Count: 2 }) throw NegocioException.Invalido("Set con formato incorrecto.");
                if (s[0] < 0 || s[1] < 0 || s[0] == s[1]) throw NegocioException.Invalido($"Marcador de set no válido: {s[0]}-{s[1]}.");
                listaSets.Add((s[0], s[1]));
            }
            if (listaSets.Count > 0 && c.JuegosPorSet is not null) ValidarMarcador(c, listaSets);
            for (var n = 0; n < listaSets.Count; n++)
                db.SetsPartido.Add(new SetPartido { Id = Guid.NewGuid(), PartidoId = pa.Id, Numero = (short)(n + 1), JuegosLocal = (short)listaSets[n].L, JuegosVisitante = (short)listaSets[n].V });
            totalSets += listaSets.Count;
            var sl = listaSets.Count(s => s.L > s.V); var sv = listaSets.Count - sl;
            if (sl > sv) { pa.LadoGanador = LadoTipo.Local; wl++; }
            else if (sv > sl) { pa.LadoGanador = LadoTipo.Visitante; wv++; }
        }
        if (totalSets == 0) throw NegocioException.Invalido("El resultado no contiene ningún set.");
        e.Estado = EncuentroEstado.Finalizado; e.PuntosLocal = (short)wl; e.PuntosVisitante = (short)wv; e.UpdatedAt = clock.GetUtcNow();
    }

    /// <summary>Set posible que gana quien hace g juegos frente a p, en un set a n juegos.</summary>
    public static bool SetPosible(int g, int p, int n) =>
        (g == n && p >= 0 && p <= n - 2) || (g == n + 1 && (p == n - 1 || p == n)) || (n == 9 && g == 9 && p == 8);

    /// <summary>Reglas del marcador de la liga (juegos por set, sets por partido, súper tie-break).</summary>
    public static void ValidarMarcador(Competicion c, IReadOnlyList<(int L, int V)> sets)
    {
        var necesarios = ((c.SetsPorPartido ?? 3) + 1) / 2;
        int wl = 0, wv = 0;
        for (var i = 0; i < sets.Count; i++)
        {
            if (wl == necesarios || wv == necesarios) throw NegocioException.Invalido("Marcador de set no válido: sobran sets, el partido ya estaba decidido.");
            var (l, v) = sets[i];
            int g = Math.Max(l, v), p = Math.Min(l, v);
            if (c.SuperTiebreak && i + 1 == c.SetsPorPartido)
            {
                if (!((g == 10 && p <= 8) || (g > 10 && g - p == 2))) throw NegocioException.Invalido($"Marcador de set no válido: {l}-{v} en el súper tie-break.");
            }
            else if (!SetPosible(g, p, c.JuegosPorSet!.Value))
                throw NegocioException.Invalido($"Marcador de set no válido: {l}-{v} en un set a {c.JuegosPorSet} juegos.");
            if (l > v) wl++; else wv++;
        }
        if (wl < necesarios && wv < necesarios) throw NegocioException.Invalido("Marcador de set no válido: faltan sets para decidir el partido.");
    }
}
