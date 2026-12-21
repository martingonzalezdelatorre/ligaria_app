using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Clubes;

/// <summary>Un turno de una pista. <c>Estado</c>: LIBRE, RESERVADA, NO_DISPONIBLE o PASADA.</summary>
public sealed record TurnoDto(DateTimeOffset Inicio, DateTimeOffset Fin, decimal Precio, string Estado);

/// <summary>
/// Único sitio donde se decide qué turnos hay, a qué precio y si están libres: lo usan la web del club, la app y la propia reserva.
/// Una pista sin franjas abre todos los días de 9:00 a 23:00 a su precio por hora (como hacía la app antes de las franjas).
/// </summary>
public static class Disponibilidad
{
    public const int MaxDias = 31;

    public static async Task<List<TurnoDto>> CalcularAsync(IAppDbContext db, Guid pistaId, DateOnly desde, int dias, DateTimeOffset ahora, CancellationToken ct)
    {
        var p = await db.Pistas.AsNoTracking().Where(x => x.Id == pistaId && x.Activa)
            .Select(x => new { x.PrecioHora, x.DuracionMin, x.Comercio.ZonaHoraria }).FirstOrDefaultAsync(ct)
            ?? throw NegocioException.NoEncontrado("La pista no existe.");
        dias = Math.Clamp(dias, 1, MaxDias);
        var zona = Zona(p.ZonaHoraria);
        var franjas = await db.FranjasPista.AsNoTracking().Where(f => f.PistaId == pistaId).ToListAsync(ct);
        if (franjas.Count == 0)
            franjas = [.. Enumerable.Range(1, 7).Select(d => new FranjaPista { DiaSemana = d, DesdeMin = 9 * 60, HastaMin = 23 * 60, PrecioHora = p.PrecioHora })];
        var hasta = desde.AddDays(dias);
        var excepciones = await db.ExcepcionesPista.AsNoTracking().Where(e => e.PistaId == pistaId && e.Fecha >= desde && e.Fecha < hasta).ToListAsync(ct);
        var inicioRango = Utc(desde, 0, zona) ?? Utc(desde, 60, zona)!.Value;
        var reservas = await db.Reservas.AsNoTracking().Where(r => r.PistaId == pistaId && r.Fin > inicioRango && r.Inicio < inicioRango.AddDays(dias + 1))
            .Select(r => new { r.Inicio, r.Fin }).ToListAsync(ct);

        var turnos = new List<TurnoDto>();
        for (var dia = desde; dia < hasta; dia = dia.AddDays(1))
        {
            var semana = dia.DayOfWeek == DayOfWeek.Sunday ? 7 : (int)dia.DayOfWeek;
            foreach (var f in franjas.Where(f => f.DiaSemana == semana).OrderBy(f => f.DesdeMin))
                for (var min = f.DesdeMin; min + p.DuracionMin <= f.HastaMin; min += p.DuracionMin)
                {
                    if (Utc(dia, min, zona) is not { } ini) continue;   // hora que no existe por el cambio de hora
                    var fin = ini.AddMinutes(p.DuracionMin);
                    var ex = excepciones.Where(e => e.Fecha == dia && e.DesdeMin < min + p.DuracionMin && e.HastaMin > min).ToList();
                    var disponible = ex.Count == 0 ? f.Disponible : ex.All(e => e.Disponible);
                    var precioHora = ex.Select(e => e.PrecioHora).FirstOrDefault(x => x is not null) ?? f.PrecioHora;
                    var estado = reservas.Any(r => r.Inicio < fin && r.Fin > ini) ? "RESERVADA"
                        : !disponible ? "NO_DISPONIBLE" : ini <= ahora ? "PASADA" : "LIBRE";
                    turnos.Add(new(ini, fin, Math.Round(precioHora * p.DuracionMin / 60m, 2), estado));
                }
        }
        return turnos;
    }

    /// <summary>Crea la reserva del turno que empieza en <paramref name="inicio"/>, si existe y está libre. No guarda: lo hace quien llama.</summary>
    public static async Task<Reserva> PrepararReservaAsync(IAppDbContext db, Guid pistaId, Guid usuarioId, DateTimeOffset inicio, DateTimeOffset ahora, CancellationToken ct)
    {
        inicio = inicio.ToUniversalTime();
        if (inicio <= ahora) throw NegocioException.Invalido("No puedes reservar una hora que ya ha pasado.");
        var zonaId = await db.Pistas.Where(x => x.Id == pistaId && x.Activa).Select(x => x.Comercio.ZonaHoraria).FirstOrDefaultAsync(ct)
            ?? throw NegocioException.NoEncontrado("La pista no existe.");
        var dia = DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(inicio, Zona(zonaId)).DateTime);
        var turno = (await CalcularAsync(db, pistaId, dia, 1, ahora, ct)).FirstOrDefault(t => t.Inicio == inicio)
            ?? throw NegocioException.Invalido("Esa hora no es un turno de la pista.");
        if (turno.Estado == "RESERVADA") throw NegocioException.Conflicto("HORA_RESERVADA", "Esa hora ya está reservada.");
        if (turno.Estado != "LIBRE") throw NegocioException.Conflicto("NO_DISPONIBLE", "Esa hora no está disponible.");
        var r = new Reserva { Id = Guid.NewGuid(), PistaId = pistaId, UsuarioId = usuarioId, Inicio = turno.Inicio, Fin = turno.Fin, Precio = turno.Precio, CreatedAt = ahora };
        for (var t = r.Inicio; t < r.Fin; t = t.AddMinutes(30))
            r.Bloques.Add(new ReservaBloque { PistaId = pistaId, Inicio = t, ReservaId = r.Id });
        return r;
    }

    public static TimeZoneInfo Zona(string id) => TimeZoneInfo.TryFindSystemTimeZoneById(id, out var z) ? z : TimeZoneInfo.Utc;

    private static DateTimeOffset? Utc(DateOnly dia, int minutos, TimeZoneInfo zona)
    {
        var local = dia.ToDateTime(TimeOnly.MinValue).AddMinutes(minutos);
        return zona.IsInvalidTime(local) ? null : new DateTimeOffset(local, zona.GetUtcOffset(local)).ToUniversalTime();
    }
}
