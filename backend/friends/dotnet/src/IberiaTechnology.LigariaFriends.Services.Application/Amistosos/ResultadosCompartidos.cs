using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;

namespace IberiaTechnology.LigariaFriends.Services.Application.Amistosos;

/// <summary>Reglas comunes a amistosos y partidos de liga sobre su resultado registrado: confirmación, borrado y plazo.</summary>
public static class ResultadosCompartidos
{
    /// <summary>Si nadie del partido confirma, el resultado se da por confirmado pasado este plazo.</summary>
    public static readonly TimeSpan PlazoConfirmacion = TimeSpan.FromHours(24);

    public static bool EstaConfirmado(int total, int confirmados, DateTimeOffset? resultadoAt, DateTimeOffset ahora) =>
        (total > 0 && confirmados >= total) || (resultadoAt is { } r && r + PlazoConfirmacion <= ahora);

    /// <summary>Un resultado nuevo anula las confirmaciones y autorizaciones de borrado dadas y confirma quien lo registra (si juega).</summary>
    public static async Task AlRegistrarResultadoAsync(IAppDbContext db, Guid uid, Guid? amistoso, Guid? partido, bool juega, DateTimeOffset ahora, CancellationToken ct)
    {
        db.Confirmaciones.RemoveRange(await db.Confirmaciones.Where(c => (amistoso != null && c.AmistosoId == amistoso) || (partido != null && c.PartidoId == partido)).ToListAsync(ct));
        db.BorradoAutorizaciones.RemoveRange(await db.BorradoAutorizaciones.Where(c => (amistoso != null && c.AmistosoId == amistoso) || (partido != null && c.PartidoId == partido)).ToListAsync(ct));
        if (juega) db.Confirmaciones.Add(new ResultadoConfirmacion { Id = Guid.NewGuid(), AmistosoId = amistoso, PartidoId = partido, UsuarioId = uid, CreatedAt = ahora });
    }

    /// <summary>Borra un amistoso y todo lo que cuelga de él.</summary>
    public static async Task BorrarAmistosoAsync(IAppDbContext db, Guid id, CancellationToken ct)
    {
        db.Confirmaciones.RemoveRange(await db.Confirmaciones.Where(x => x.AmistosoId == id).ToListAsync(ct));
        db.BorradoAutorizaciones.RemoveRange(await db.BorradoAutorizaciones.Where(x => x.AmistosoId == id).ToListAsync(ct));
        db.Marcadores.RemoveRange(await db.Marcadores.Where(x => x.AmistosoId == id).ToListAsync(ct));
        db.ResultadosPuntosAmistoso.RemoveRange(await db.ResultadosPuntosAmistoso.Where(x => x.AmistosoId == id).ToListAsync(ct));
        db.SetsAmistoso.RemoveRange(await db.SetsAmistoso.Where(x => x.AmistosoId == id).ToListAsync(ct));
        db.AmistososJugadores.RemoveRange(await db.AmistososJugadores.Where(x => x.AmistosoId == id).ToListAsync(ct));
        db.Amistosos.RemoveRange(await db.Amistosos.Where(x => x.Id == id).ToListAsync(ct));
    }

    /// <summary>Borra un partido de liga y todo lo que cuelga de él.</summary>
    public static async Task BorrarPartidosAsync(IAppDbContext db, IReadOnlyCollection<Guid> ids, CancellationToken ct)
    {
        if (ids.Count == 0) return;
        db.Confirmaciones.RemoveRange(await db.Confirmaciones.Where(x => x.PartidoId != null && ids.Contains(x.PartidoId.Value)).ToListAsync(ct));
        db.BorradoAutorizaciones.RemoveRange(await db.BorradoAutorizaciones.Where(x => x.PartidoId != null && ids.Contains(x.PartidoId.Value)).ToListAsync(ct));
        db.Marcadores.RemoveRange(await db.Marcadores.Where(x => x.PartidoId != null && ids.Contains(x.PartidoId.Value)).ToListAsync(ct));
        db.ResultadosPuntos.RemoveRange(await db.ResultadosPuntos.Where(x => ids.Contains(x.PartidoId)).ToListAsync(ct));
        db.SetsPartido.RemoveRange(await db.SetsPartido.Where(x => ids.Contains(x.PartidoId)).ToListAsync(ct));
        db.Partidos.RemoveRange(await db.Partidos.Where(x => ids.Contains(x.Id)).ToListAsync(ct));
    }
}
