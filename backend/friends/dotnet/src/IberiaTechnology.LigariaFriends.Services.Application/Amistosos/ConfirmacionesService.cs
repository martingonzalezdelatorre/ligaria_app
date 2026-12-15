using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Amistosos;

/// <summary>Confirmación del resultado por los jugadores (con autoconfirmación a las 24 h) y borrado autorizado: reemplaza a <c>confirmar_resultado</c>, <c>autorizar_borrado</c>, <c>retirar_autorizacion_borrado</c> y <c>v_confirmaciones</c>.</summary>
public sealed class ConfirmacionesService(IAppDbContext db, TimeProvider clock)
{
    private readonly Notificador avisos = new(db, clock);

    private async Task<(Amistoso? A, Partido? P)> ResolverAsync(Guid? amistoso, Guid? partido, CancellationToken ct)
    {
        if ((amistoso is null) == (partido is null)) throw NegocioException.Invalido("Indica un partido.");
        if (amistoso is { } a)
            return (await db.Amistosos.FirstOrDefaultAsync(x => x.Id == a, ct) ?? throw NegocioException.NoEncontrado("Partido no encontrado."), null);
        return (null, await db.Partidos.FirstOrDefaultAsync(x => x.Id == partido!.Value, ct) ?? throw NegocioException.NoEncontrado("Partido no encontrado."));
    }

    private async Task<List<Guid>> JugadoresAsync(Amistoso? a, Partido? p, CancellationToken ct) => a is not null
        ? await db.AmistososJugadores.Where(j => j.AmistosoId == a.Id).Select(j => j.UsuarioId).ToListAsync(ct)
        : await db.ParticipantesJugadores.Where(j => j.ParticipanteId == p!.LocalId || j.ParticipanteId == p.VisitanteId).Select(j => j.UsuarioId).ToListAsync(ct);

    /// <summary>Estado de confirmación de los partidos con resultado de un grupo (o de los amistosos sin grupo visibles para ti).</summary>
    public async Task<List<ConfirmacionDto>> DelGrupoAsync(Guid uid, Guid? grupo, CancellationToken ct)
    {
        if (grupo is { } g && !await db.GruposMiembros.AnyAsync(m => m.GrupoId == g && m.UsuarioId == uid, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var ahora = clock.GetUtcNow();
        var qa = db.Amistosos.AsNoTracking().Where(a => a.Estado == PartidoEstado.Jugado && a.GrupoId == grupo);
        if (grupo is null) qa = qa.Where(a => a.CreadoPor == uid || a.Jugadores.Any(j => j.UsuarioId == uid));
        var amistosos = await qa.Select(a => new { a.Id, a.ResultadoAt, Jug = a.Jugadores.Select(j => j.UsuarioId).ToList() }).ToListAsync(ct);
        var partidos = grupo is null ? [] : await db.Partidos.AsNoTracking().Where(p => p.Estado == PartidoEstado.Jugado && p.Liga.GrupoId == grupo)
            .Select(p => new { p.Id, p.ResultadoAt, p.LocalId, p.VisitanteId }).ToListAsync(ct);
        var ids = amistosos.Select(a => a.Id).Concat(partidos.Select(p => p.Id)).ToList();
        var conf = await db.Confirmaciones.AsNoTracking().Where(c => (c.AmistosoId != null && ids.Contains(c.AmistosoId.Value)) || (c.PartidoId != null && ids.Contains(c.PartidoId.Value))).ToListAsync(ct);
        var borr = await db.BorradoAutorizaciones.AsNoTracking().Where(c => (c.AmistosoId != null && ids.Contains(c.AmistosoId.Value)) || (c.PartidoId != null && ids.Contains(c.PartidoId.Value))).ToListAsync(ct);
        var pjug = partidos.Count == 0 ? [] : await db.ParticipantesJugadores.AsNoTracking()
            .Where(j => partidos.Select(p => p.LocalId).Contains(j.ParticipanteId) || partidos.Select(p => p.VisitanteId).Contains(j.ParticipanteId)).ToListAsync(ct);

        ConfirmacionDto Fila(Guid id, DateTimeOffset? resAt, List<Guid> jug)
        {
            var c = conf.Where(x => (x.AmistosoId ?? x.PartidoId) == id).ToList();
            var yoJuego = jug.Contains(uid);
            var b = borr.Where(x => (x.AmistosoId ?? x.PartidoId) == id).ToList();
            return new(id, jug.Count, c.Count, yoJuego, c.Any(x => x.UsuarioId == uid), ResultadosCompartidos.EstaConfirmado(jug.Count, c.Count, resAt, ahora),
                resAt + ResultadosCompartidos.PlazoConfirmacion, yoJuego ? b.Count : 0, b.Any(x => x.UsuarioId == uid));
        }
        return amistosos.Select(a => Fila(a.Id, a.ResultadoAt, a.Jug))
            .Concat(partidos.Select(p => Fila(p.Id, p.ResultadoAt, pjug.Where(j => j.ParticipanteId == p.LocalId || j.ParticipanteId == p.VisitanteId).Select(j => j.UsuarioId).ToList()))).ToList();
    }

    public async Task ConfirmarAsync(Guid uid, Guid? amistoso, Guid? partido, CancellationToken ct)
    {
        var (a, p) = await ResolverAsync(amistoso, partido, ct);
        if ((a?.Estado ?? p!.Estado) != PartidoEstado.Jugado) throw NegocioException.Conflicto("SIN_RESULTADO", "El partido aún no tiene resultado.");
        if (!(await JugadoresAsync(a, p, ct)).Contains(uid)) throw NegocioException.Prohibido("Solo los jugadores del partido pueden confirmar el resultado.");
        if (!await db.Confirmaciones.AnyAsync(c => c.UsuarioId == uid && (a != null ? c.AmistosoId == a.Id : c.PartidoId == p!.Id), ct))
        {
            db.Confirmaciones.Add(new ResultadoConfirmacion { Id = Guid.NewGuid(), AmistosoId = a?.Id, PartidoId = p?.Id, UsuarioId = uid, CreatedAt = clock.GetUtcNow() });
            await db.SaveChangesAsync(ct);
        }
    }

    /// <summary>Autoriza borrar un partido con resultado. Cuando lo han autorizado todos sus jugadores se borra y devuelve true.</summary>
    public async Task<bool> AutorizarBorradoAsync(Guid uid, Guid? amistoso, Guid? partido, CancellationToken ct)
    {
        var (a, p) = await ResolverAsync(amistoso, partido, ct);
        var jug = await JugadoresAsync(a, p, ct);
        if (!jug.Contains(uid)) throw NegocioException.Prohibido("Solo los jugadores del partido pueden autorizar su borrado.");
        if ((a?.Estado ?? p!.Estado) != PartidoEstado.Jugado) throw NegocioException.Conflicto("SIN_RESULTADO", "El partido no tiene resultado: no necesita autorización para borrarse.");
        var nuevo = false;
        if (!await db.BorradoAutorizaciones.AnyAsync(b => b.UsuarioId == uid && (a != null ? b.AmistosoId == a.Id : b.PartidoId == p!.Id), ct))
        {
            db.BorradoAutorizaciones.Add(new BorradoAutorizacion { Id = Guid.NewGuid(), AmistosoId = a?.Id, PartidoId = p?.Id, UsuarioId = uid, CreatedAt = clock.GetUtcNow() });
            nuevo = true;
        }
        await db.SaveChangesAsync(ct);
        var dadas = await db.BorradoAutorizaciones.CountAsync(b => a != null ? b.AmistosoId == a.Id : b.PartidoId == p!.Id, ct);
        var ruta = a is not null ? new Dictionary<string, object?> { ["ruta"] = "amistoso", ["amistoso_id"] = a.Id } : new Dictionary<string, object?> { ["ruta"] = "partido", ["partido_id"] = p!.Id };
        if (dadas < jug.Count)
        {
            if (nuevo)
                await avisos.AvisarAAsync(jug, Notificador.Tipos.BorradoPartido, "Borrado de partido autorizado",
                    $"{await avisos.NombreAsync(uid, ct)} ha autorizado borrar un partido con resultado ({dadas}/{jug.Count}). Entra en el partido para autorizarlo tú también o ignóralo si no estás de acuerdo.", ruta, uid, ct);
            await db.SaveChangesAsync(ct);
            return false;
        }
        if (a is not null) await ResultadosCompartidos.BorrarAmistosoAsync(db, a.Id, ct);
        else await ResultadosCompartidos.BorrarPartidosAsync(db, [p!.Id], ct);
        await avisos.AvisarAAsync(jug, Notificador.Tipos.BorradoPartido, "Partido borrado",
            "Se ha borrado un partido con resultado tras la autorización de todos sus jugadores.", new Dictionary<string, object?>(), uid, ct);
        await db.SaveChangesAsync(ct);
        return true;
    }

    public async Task RetirarAutorizacionAsync(Guid uid, Guid? amistoso, Guid? partido, CancellationToken ct)
    {
        if ((amistoso is null) == (partido is null)) throw NegocioException.Invalido("Indica un partido.");
        db.BorradoAutorizaciones.RemoveRange(await db.BorradoAutorizaciones.Where(b => b.UsuarioId == uid && b.AmistosoId == amistoso && b.PartidoId == partido).ToListAsync(ct));
        await db.SaveChangesAsync(ct);
    }
}
