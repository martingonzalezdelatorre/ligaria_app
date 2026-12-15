using System.Text.Json;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Amistosos;

/// <summary>Marcador en directo: quien puntúa lo publica y los demás lo consultan. Reemplaza a <c>publicar_marcador</c> y a la tabla <c>marcador_vivo</c> (sin realtime: la app consulta periódicamente).</summary>
public sealed class MarcadorService(IAppDbContext db, TimeProvider clock)
{
    /// <summary>Un marcador sin actualizar durante este tiempo se considera abandonado.</summary>
    public static readonly TimeSpan Caducidad = TimeSpan.FromHours(3);

    private Task<bool> EsMiembroAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid, ct);
    private Task<bool> EsAdminAsync(Guid uid, Guid grupo, CancellationToken ct) => db.GruposMiembros.AnyAsync(m => m.GrupoId == grupo && m.UsuarioId == uid && m.Rol == RolGrupo.Admin, ct);

    public async Task PublicarAsync(Guid uid, Guid? amistoso, Guid? partido, JsonElement? estado, CancellationToken ct)
    {
        if ((amistoso is null) == (partido is null)) throw NegocioException.Invalido("Indica un partido.");
        var borrar = estado is null || estado.Value.ValueKind is JsonValueKind.Null or JsonValueKind.Undefined;
        if (!borrar && estado!.Value.ValueKind != JsonValueKind.Object) throw NegocioException.Invalido("Marcador no válido.");
        var json = borrar ? null : estado!.Value.GetRawText();
        if (json is { Length: > 4000 }) throw NegocioException.Invalido("Marcador no válido.");

        Guid? grupo;
        if (amistoso is { } id)
        {
            var a = await db.Amistosos.AsNoTracking().FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw NegocioException.Prohibido("No puedes puntuar este partido.");
            var puede = a.CreadoPor == uid || (a.GrupoId is { } g && await EsAdminAsync(uid, g, ct)) || await db.AmistososJugadores.AnyAsync(j => j.AmistosoId == id && j.UsuarioId == uid, ct);
            if (!puede) throw NegocioException.Prohibido("No puedes puntuar este partido.");
            grupo = a.GrupoId;
        }
        else
        {
            var p = await db.Partidos.AsNoTracking().Include(x => x.Liga).FirstOrDefaultAsync(x => x.Id == partido!.Value, ct) ?? throw NegocioException.Prohibido("No puedes puntuar este partido.");
            var puede = await EsAdminAsync(uid, p.Liga.GrupoId, ct) || await db.ParticipantesJugadores.AnyAsync(j => j.UsuarioId == uid && (j.ParticipanteId == p.LocalId || j.ParticipanteId == p.VisitanteId), ct);
            if (!puede) throw NegocioException.Prohibido("No puedes puntuar este partido.");
            grupo = p.Liga.GrupoId;
        }

        var fila = await db.Marcadores.FirstOrDefaultAsync(m => amistoso != null ? m.AmistosoId == amistoso : m.PartidoId == partido, ct);
        if (borrar) { if (fila is not null) db.Marcadores.Remove(fila); }
        else
        {
            if (fila is null) db.Marcadores.Add(fila = new MarcadorVivo { Id = Guid.NewGuid(), GrupoId = grupo, AmistosoId = amistoso, PartidoId = partido });
            (fila.Estado, fila.UpdatedAt, fila.ActualizadoPor) = (json!, clock.GetUtcNow(), uid);
        }
        await db.SaveChangesAsync(ct);
    }

    private async Task<bool> VeAsync(Guid uid, MarcadorVivo m, CancellationToken ct)
    {
        if (m.GrupoId is { } g && await EsMiembroAsync(uid, g, ct)) return true;
        return m.AmistosoId is { } a && await db.Amistosos.AnyAsync(x => x.Id == a && (x.CreadoPor == uid || x.Jugadores.Any(j => j.UsuarioId == uid) || (x.GrupoId != null && db.GruposMiembros.Any(gm => gm.GrupoId == x.GrupoId && gm.UsuarioId == uid))), ct);
    }

    /// <summary>JSON del marcador del partido, o null si no se está puntuando (o no puedes verlo).</summary>
    public async Task<string?> VerAsync(Guid uid, Guid? amistoso, Guid? partido, CancellationToken ct)
    {
        if ((amistoso is null) == (partido is null)) throw NegocioException.Invalido("Indica un partido.");
        var m = await db.Marcadores.AsNoTracking().FirstOrDefaultAsync(x => amistoso != null ? x.AmistosoId == amistoso : x.PartidoId == partido, ct);
        return m is not null && await VeAsync(uid, m, ct) ? m.Estado : null;
    }

    /// <summary>Ids de los partidos del grupo (o amistosos sin grupo) que se están puntuando ahora mismo.</summary>
    public async Task<List<Guid>> EnDirectoAsync(Guid uid, Guid? grupo, CancellationToken ct)
    {
        var limite = clock.GetUtcNow() - Caducidad;
        var f = await db.Marcadores.AsNoTracking().Where(m => m.GrupoId == grupo && m.UpdatedAt > limite).ToListAsync(ct);
        var res = new List<Guid>();
        foreach (var m in f) if (await VeAsync(uid, m, ct)) res.Add((m.AmistosoId ?? m.PartidoId)!.Value);
        return res;
    }
}
