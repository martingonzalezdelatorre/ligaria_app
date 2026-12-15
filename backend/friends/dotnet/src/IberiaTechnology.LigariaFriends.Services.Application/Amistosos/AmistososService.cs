using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Ligas;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Amistosos;

/// <summary>Amistosos (partidos sueltos, de un grupo o entre amigos): reemplaza a <c>crear_amistoso</c>, <c>registrar_resultado_amistoso</c>, <c>guardar_puntos</c> y <c>v_amistosos</c>.</summary>
public sealed class AmistososService(IAppDbContext db, TimeProvider clock)
{
    private readonly Notificador avisos = new(db, clock);

    private Task<bool> EsMiembroAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid, ct);
    private Task<bool> EsAdminAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid && m.Rol == RolGrupo.Admin, ct);

    /// <summary>Lo ve quien lo creó, quien juega y, si tiene grupo, sus miembros.</summary>
    internal async Task<bool> VeAsync(Guid uid, Amistoso a, CancellationToken ct) =>
        a.CreadoPor == uid || await db.AmistososJugadores.AnyAsync(j => j.AmistosoId == a.Id && j.UsuarioId == uid, ct)
        || (a.GrupoId is { } g && await EsMiembroAsync(uid, g, ct));

    private async Task<bool> PuedeJugarConAsync(Guid uid, Guid otro, CancellationToken ct)
    {
        if (otro == uid) return true;
        if (await db.Contactos.AnyAsync(c => c.UsuarioId == uid && c.ContactoId == otro, ct)) return true;
        var mios = db.GruposMiembros.Where(m => m.UsuarioId == uid).Select(m => m.GrupoId);
        return await db.GruposMiembros.AnyAsync(m => m.UsuarioId == otro && mios.Contains(m.GrupoId), ct);
    }

    private static string NombreCorto(Usuario u) => !string.IsNullOrWhiteSpace(u.Apodo) ? u.Apodo!.Trim() : !string.IsNullOrWhiteSpace(u.Nombre) ? u.Nombre!.Trim() : "Jugador";

    public async Task<List<AmistosoDto>> ListarAsync(Guid uid, Guid? grupo, CancellationToken ct)
    {
        if (grupo is { } g && !await EsMiembroAsync(uid, g, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var q = db.Amistosos.AsNoTracking().Where(a => a.GrupoId == grupo);
        if (grupo is null) q = q.Where(a => a.CreadoPor == uid || a.Jugadores.Any(j => j.UsuarioId == uid));
        var f = await q.OrderByDescending(a => a.CreatedAt).Select(a => new
        {
            a.Id, a.GrupoId, a.Deporte, a.Estado, a.SetsParaGanar, a.Ganador, a.FechaHora, a.Lugar, a.CreadoPor,
            Jug = a.Jugadores.Select(j => new { j.Lado, j.Usuario }).ToList(),
            Sets = a.Sets.Select(s => new { s.Numero, s.JuegosLocal, s.JuegosVisitante }).ToList(),
        }).ToListAsync(ct);
        string Lado(IEnumerable<Usuario> us) => string.Join(" / ", us.Select(NombreCorto).Order(StringComparer.CurrentCultureIgnoreCase));
        return f.Select(x => new AmistosoDto(x.Id, x.GrupoId, x.Deporte.ToCodigo(),
            Lado(x.Jug.Where(j => j.Lado == Domain.Enums.Lado.Local).Select(j => j.Usuario)),
            Lado(x.Jug.Where(j => j.Lado == Domain.Enums.Lado.Visitante).Select(j => j.Usuario)),
            x.Estado.ToCodigo(), x.SetsParaGanar, x.Ganador?.ToCodigo(),
            x.Sets.Count == 0 ? null : string.Join(' ', x.Sets.OrderBy(s => s.Numero).Select(s => ReglasSets.Formato(s.JuegosLocal, s.JuegosVisitante))),
            x.FechaHora, x.Lugar, x.CreadoPor)).ToList();
    }

    public async Task<Guid> CrearAsync(Guid uid, CrearAmistosoRequest r, CancellationToken ct)
    {
        await db.ExigirJugadoresAsync(ct, [uid, .. (r.Local ?? []), .. (r.Visitante ?? [])]);
        if (r.GrupoId is { } g && !await EsMiembroAsync(uid, g, ct)) throw NegocioException.Prohibido("No perteneces a este grupo.");
        var local = r.Local ?? []; var visit = r.Visitante ?? [];
        if (local.Count is < 1 or > 2 || local.Count != visit.Count) throw NegocioException.Invalido("Cada lado necesita 1 jugador (individual) o 2 (pareja), y los dos el mismo número.");
        if (local.Intersect(visit).Any()) throw NegocioException.Invalido("Un jugador no puede estar en los dos lados.");
        if (local.Distinct().Count() != local.Count || visit.Distinct().Count() != visit.Count) throw NegocioException.Invalido("Hay un jugador repetido.");
        if (r.SetsParaGanar is < 1 or > 3) throw NegocioException.Invalido("Formato de sets no válido.");
        var deporte = CodigosParse.DeCodigo<Deporte>(r.Deporte) ?? throw NegocioException.Invalido("Deporte no válido.");
        var lugar = string.IsNullOrWhiteSpace(r.Lugar) ? null : r.Lugar.Trim();
        if (lugar is { Length: > 200 }) throw NegocioException.Invalido("El lugar es demasiado largo.");
        foreach (var u in local.Concat(visit))
        {
            var deGrupo = r.GrupoId is { } gg && await EsMiembroAsync(u, gg, ct);
            if (!(deGrupo || await PuedeJugarConAsync(uid, u, ct))) throw NegocioException.Prohibido("Solo puedes jugar con tus amigos o con miembros de tus grupos.");
        }
        var ahora = clock.GetUtcNow();
        var a = new Amistoso
        {
            Id = Guid.NewGuid(), GrupoId = r.GrupoId, Deporte = deporte, SetsParaGanar = r.SetsParaGanar, FechaHora = r.FechaHora, Lugar = lugar,
            Estado = r.FechaHora is null ? PartidoEstado.Propuesto : PartidoEstado.Programado, CreadoPor = uid, CreatedAt = ahora, UpdatedAt = ahora,
        };
        foreach (var u in local) a.Jugadores.Add(new AmistosoJugador { AmistosoId = a.Id, UsuarioId = u, Lado = Lado.Local });
        foreach (var u in visit) a.Jugadores.Add(new AmistosoJugador { AmistosoId = a.Id, UsuarioId = u, Lado = Lado.Visitante });
        db.Amistosos.Add(a);
        await db.SaveChangesAsync(ct);
        return a.Id;
    }

    private async Task<Amistoso> CargarAsync(Guid id, CancellationToken ct) =>
        await db.Amistosos.Include(a => a.Sets).FirstOrDefaultAsync(a => a.Id == id, ct) ?? throw NegocioException.NoEncontrado("Partido no encontrado.");

    private async Task<bool> PuedeEscribirAsync(Guid uid, Amistoso a, CancellationToken ct) =>
        a.CreadoPor == uid || (a.GrupoId is { } g && await EsAdminAsync(uid, g, ct)) || await db.AmistososJugadores.AnyAsync(j => j.AmistosoId == a.Id && j.UsuarioId == uid, ct);

    /// <summary>Registra (o corrige) el resultado; quien lo registra lo confirma si juega, y los demás deben confirmarlo.</summary>
    public async Task<string> RegistrarResultadoAsync(Guid uid, Guid id, RegistrarResultadoRequest r, CancellationToken ct)
    {
        var a = await CargarAsync(id, ct);
        if (!await PuedeEscribirAsync(uid, a, ct)) throw NegocioException.Prohibido("No puedes registrar el resultado de este partido.");
        var sets = r.Sets ?? [];
        var ganador = ReglasSets.Validar(sets, a.SetsParaGanar);
        db.SetsAmistoso.RemoveRange(a.Sets);
        a.Sets.Clear();
        for (var i = 0; i < sets.Count; i++) a.Sets.Add(new SetAmistoso { AmistosoId = a.Id, Numero = i + 1, JuegosLocal = sets[i].Local, JuegosVisitante = sets[i].Visitante });
        a.Estado = PartidoEstado.Jugado; a.Ganador = ganador; a.ResultadoAt = clock.GetUtcNow();
        db.ResultadosPuntosAmistoso.RemoveRange(await db.ResultadosPuntosAmistoso.Where(x => x.AmistosoId == id).ToListAsync(ct));
        var juega = await db.AmistososJugadores.AnyAsync(j => j.AmistosoId == id && j.UsuarioId == uid, ct);
        await ResultadosCompartidos.AlRegistrarResultadoAsync(db, uid, id, null, juega, clock.GetUtcNow(), ct);
        await avisos.AvisarAAsync(await db.AmistososJugadores.Where(j => j.AmistosoId == id).Select(j => j.UsuarioId).ToListAsync(ct), Notificador.Tipos.ResultadoPorConfirmar, "Resultado por confirmar",
            "Se ha registrado el resultado de un amistoso. Confírmalo.", new Dictionary<string, object?> { ["ruta"] = "amistoso", ["amistoso_id"] = id, ["grupo_id"] = a.GrupoId }, uid, ct);
        await db.SaveChangesAsync(ct);
        return ganador.ToCodigo();
    }

    public async Task GuardarPuntosAsync(Guid uid, Guid id, string? puntos, CancellationToken ct)
    {
        var a = await CargarAsync(id, ct);
        if (puntos is null || puntos.Length is < 4 or > 800 || puntos.Any(c => c is not ('L' or 'V'))) throw NegocioException.Invalido("Formato de puntos no válido.");
        if (a.Estado != PartidoEstado.Jugado) throw NegocioException.Conflicto("SIN_RESULTADO", "El partido aún no tiene resultado.");
        if (!await PuedeEscribirAsync(uid, a, ct)) throw NegocioException.Prohibido("No puedes guardar los puntos de este partido.");
        var pv = puntos.Count(c => c == 'V'); var pl = puntos.Length - pv;
        var fila = await db.ResultadosPuntosAmistoso.FirstOrDefaultAsync(x => x.AmistosoId == id, ct);
        if (fila is null) db.ResultadosPuntosAmistoso.Add(fila = new ResultadoPuntosAmistoso { AmistosoId = id });
        (fila.Puntos, fila.PuntosLocal, fila.PuntosVisitante, fila.RegistradoPor, fila.CreatedAt) = (puntos, pl, pv, uid, clock.GetUtcNow());
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Un amistoso sin resultado lo borra quien lo creó o el administrador del grupo; con resultado solo se borra con la autorización de todos sus jugadores.</summary>
    public async Task EliminarAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var a = await CargarAsync(id, ct);
        if (!(a.CreadoPor == uid || (a.GrupoId is { } g && await EsAdminAsync(uid, g, ct)))) throw NegocioException.Prohibido("No puedes borrar este partido.");
        if (a.Estado == PartidoEstado.Jugado) throw NegocioException.Conflicto("BORRADO_NO_AUTORIZADO", "Un partido con resultado solo se borra con la autorización de todos sus jugadores.");
        await ResultadosCompartidos.BorrarAmistosoAsync(db, id, ct);
        await db.SaveChangesAsync(ct);
    }
}
