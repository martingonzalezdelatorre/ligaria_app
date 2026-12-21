using System.Globalization;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Clubes;

/// <summary>Lo que gestiona el dueño de un club desde su web: ficha, pistas, tarifas, excepciones y reservas.</summary>
public sealed class ClubService(IAppDbContext db, TimeProvider clock)
{
    private readonly Notificador avisos = new(db, clock);

    private async Task<Comercio> MiClubAsync(Guid uid, CancellationToken ct) =>
        await db.Comercios.Where(c => c.OwnerId == uid && c.Tipo == ComercioTipo.Club).OrderBy(c => c.CreatedAt).FirstOrDefaultAsync(ct)
        ?? throw NegocioException.NoEncontrado("Tu cuenta no tiene un club asociado.");

    private async Task<Pista> MiPistaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        return await db.Pistas.FirstOrDefaultAsync(p => p.Id == id && p.ComercioId == club.Id, ct) ?? throw NegocioException.NoEncontrado("Pista no encontrada.");
    }

    // ───────── Ficha ─────────
    private static ClubDto Dto(Comercio c) => new(c.Id, c.Nombre, c.Descripcion, c.Ciudad, c.Direccion, c.Latitud, c.Longitud, c.Telefono, c.ZonaHoraria);
    private static string? Texto(string? v, int max)
    {
        var t = string.IsNullOrWhiteSpace(v) ? null : v.Trim();
        return t is null || t.Length <= max ? t : throw NegocioException.Invalido("Algún dato es demasiado largo.");
    }
    private static void Ubicacion(double? lat, double? lng)
    {
        if (lat is null != lng is null || lat is < -90 or > 90 || lng is < -180 or > 180) throw NegocioException.Invalido("La ubicación no es válida.");
    }

    public async Task<ClubDto> MioAsync(Guid uid, CancellationToken ct) => Dto(await MiClubAsync(uid, ct));

    public async Task<ClubDto> ActualizarAsync(Guid uid, GuardarClubRequest r, CancellationToken ct)
    {
        var c = await MiClubAsync(uid, ct);
        var nombre = Texto(r.Nombre, 160) ?? throw NegocioException.Invalido("El nombre es obligatorio.");
        Ubicacion(r.Latitud, r.Longitud);
        (c.Nombre, c.Descripcion, c.Ciudad, c.Direccion) = (nombre, Texto(r.Descripcion, 1000), Texto(r.Ciudad, 120), Texto(r.Direccion, 250));
        (c.Latitud, c.Longitud, c.Telefono, c.UpdatedAt) = (r.Latitud, r.Longitud, Texto(r.Telefono, 30), clock.GetUtcNow());
        await db.SaveChangesAsync(ct);
        return Dto(c);
    }

    // ───────── Pistas ─────────
    private static ClubPistaDto Dto(Pista p) => new(p.Id, p.Nombre, p.Deporte, p.Cubierta, p.DuracionMin, p.PrecioHora, p.Latitud, p.Longitud, p.Activa);

    public async Task<List<ClubPistaDto>> PistasAsync(Guid uid, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        return (await db.Pistas.AsNoTracking().Where(p => p.ComercioId == club.Id).OrderBy(p => p.Nombre).ToListAsync(ct)).Select(Dto).ToList();
    }

    private static void Aplicar(Pista p, GuardarClubPistaRequest r)
    {
        var nombre = Texto(r.Nombre, 120) ?? throw NegocioException.Invalido("El nombre es obligatorio.");
        var deporte = Deportes.Pista(r.Deporte) ?? throw NegocioException.Invalido("El deporte no es válido.");
        if (r.DuracionMin is not (60 or 90)) throw NegocioException.Invalido("Las reservas duran 60 o 90 minutos.");
        Precio(r.PrecioHora);
        Ubicacion(r.Latitud, r.Longitud);
        (p.Nombre, p.Deporte, p.Cubierta, p.DuracionMin) = (nombre, deporte, r.Cubierta, r.DuracionMin);
        (p.PrecioHora, p.Latitud, p.Longitud) = (Math.Round(r.PrecioHora, 2), r.Latitud, r.Longitud);
    }

    private static void Precio(decimal p)
    {
        if (p is < 0 or > 99_999m) throw NegocioException.Invalido("El precio por hora no es válido.");
    }

    /// <summary>Nace sin publicar: se activa cuando ya tiene franjas.</summary>
    public async Task<Guid> CrearPistaAsync(Guid uid, GuardarClubPistaRequest r, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        var p = new Pista { Id = Guid.NewGuid(), ComercioId = club.Id, Activa = false, CreatedAt = clock.GetUtcNow() };
        Aplicar(p, r);
        db.Pistas.Add(p);
        // Si el club ya tiene tarifas, la pista nace con sus horarios y precios puestos.
        db.FranjasPista.AddRange(Franjas(p.Id, await db.TarifasClub.AsNoTracking().Where(t => t.ComercioId == club.Id).ToListAsync(ct)));
        await db.SaveChangesAsync(ct);
        return p.Id;
    }

    public async Task ActualizarPistaAsync(Guid uid, Guid id, GuardarClubPistaRequest r, CancellationToken ct)
    {
        var p = await MiPistaAsync(uid, id, ct);
        Aplicar(p, r);
        if (r.Activa && !p.Activa && !await db.FranjasPista.AnyAsync(f => f.PistaId == id && f.Disponible, ct))
            throw NegocioException.Conflicto("SIN_FRANJAS", "Añade horarios y precios antes de publicar la pista.");
        p.Activa = r.Activa;
        await db.SaveChangesAsync(ct);
    }

    public async Task EliminarPistaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var p = await MiPistaAsync(uid, id, ct);
        var ahora = clock.GetUtcNow();
        if (await db.Reservas.AnyAsync(x => x.PistaId == id && x.Fin > ahora, ct))
            throw NegocioException.Conflicto("CON_RESERVAS", "La pista tiene reservas pendientes: cancélalas o despublícala.");
        db.Pistas.Remove(p);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Franjas y excepciones ─────────
    private static int Minutos(string? hora)
    {
        if (hora == "24:00") return 1440;
        if (TimeOnly.TryParseExact(hora, "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out var t) && t.Minute % 30 == 0)
            return t.Hour * 60 + t.Minute;
        throw NegocioException.Invalido("Las horas van en punto o y media (HH:mm).");
    }
    private static string Hora(int min) => $"{min / 60:00}:{min % 60:00}";

    public async Task<List<FranjaDto>> FranjasAsync(Guid uid, Guid pista, CancellationToken ct)
    {
        await MiPistaAsync(uid, pista, ct);
        return (await db.FranjasPista.AsNoTracking().Where(f => f.PistaId == pista).OrderBy(f => f.DiaSemana).ThenBy(f => f.DesdeMin).ToListAsync(ct))
            .Select(f => new FranjaDto(f.DiaSemana, Hora(f.DesdeMin), Hora(f.HastaMin), f.PrecioHora, f.Disponible)).ToList();
    }

    /// <summary>Sustituye la semana completa de la pista.</summary>
    public async Task GuardarFranjasAsync(Guid uid, Guid pista, IReadOnlyList<FranjaDto> franjas, CancellationToken ct)
    {
        var p = await MiPistaAsync(uid, pista, ct);
        var nuevas = franjas.Select(f =>
        {
            var (d, h) = (Minutos(f.Desde), Minutos(f.Hasta));
            if (f.DiaSemana is < 1 or > 7 || d >= h) throw NegocioException.Invalido("Hay una franja con el día o las horas mal puestos.");
            Precio(f.PrecioHora);
            return new FranjaPista { Id = Guid.NewGuid(), PistaId = pista, DiaSemana = f.DiaSemana, DesdeMin = d, HastaMin = h, PrecioHora = Math.Round(f.PrecioHora, 2), Disponible = f.Disponible };
        }).ToList();
        if (nuevas.GroupBy(f => f.DiaSemana).Any(g => g.OrderBy(f => f.DesdeMin).Zip(g.OrderBy(f => f.DesdeMin).Skip(1)).Any(x => x.First.HastaMin > x.Second.DesdeMin)))
            throw NegocioException.Invalido("Hay franjas que se solapan el mismo día.");
        db.FranjasPista.RemoveRange(await db.FranjasPista.Where(f => f.PistaId == pista).ToListAsync(ct));
        db.FranjasPista.AddRange(nuevas);
        // Sin franjas la pista abriría con el horario por defecto: se despublica.
        if (!nuevas.Any(f => f.Disponible)) p.Activa = false;
        await db.SaveChangesAsync(ct);
    }

    // ───────── Tarifas del club ─────────
    private static TarifaDto Dto(TarifaClub t) =>
        new(t.Id, t.Nombre, Enumerable.Range(1, 7).Where(d => (t.Dias & (1 << (d - 1))) != 0).ToArray(), Hora(t.DesdeMin), Hora(t.HastaMin), t.PrecioHora, t.Disponible, t.Deporte);

    /// <summary>Semana de una pista de ese deporte: las tarifas del deporte mandan y las de «todos» rellenan solo los huecos que dejan.</summary>
    private static List<FranjaPista> FranjasDe(Guid pista, string deporte, IEnumerable<TarifaClub> tarifas)
    {
        var propias = Franjas(pista, tarifas.Where(t => t.Deporte == deporte));
        var generales = Franjas(pista, tarifas.Where(t => t.Deporte is null));
        var resultado = new List<FranjaPista>(propias);
        foreach (var g in generales)
        {
            // Se le quitan los tramos que ya cubre una tarifa del deporte ese día.
            var trozos = new List<(int D, int H)> { (g.DesdeMin, g.HastaMin) };
            foreach (var x in propias.Where(f => f.DiaSemana == g.DiaSemana))
                trozos = trozos.SelectMany(t => x.HastaMin <= t.D || x.DesdeMin >= t.H ? [t]
                    : new[] { (t.D, Math.Min(t.H, x.DesdeMin)), (Math.Max(t.D, x.HastaMin), t.H) }.Where(r => r.Item1 < r.Item2)).ToList();
            resultado.AddRange(trozos.Select(t => new FranjaPista { Id = Guid.NewGuid(), PistaId = pista, DiaSemana = g.DiaSemana, DesdeMin = t.D, HastaMin = t.H, PrecioHora = g.PrecioHora, Disponible = g.Disponible }));
        }
        return resultado;
    }

    /// <summary>Convierte las tarifas en la semana de una pista: un tramo por tarifa y día.</summary>
    private static List<FranjaPista> Franjas(Guid pista, IEnumerable<TarifaClub> tarifas) =>
        tarifas.SelectMany(t => Enumerable.Range(1, 7).Where(d => (t.Dias & (1 << (d - 1))) != 0).Select(d => new FranjaPista
        {
            Id = Guid.NewGuid(), PistaId = pista, DiaSemana = d, DesdeMin = t.DesdeMin, HastaMin = t.HastaMin, PrecioHora = t.PrecioHora, Disponible = t.Disponible,
        })).ToList();

    private static bool Solapan(IEnumerable<FranjaPista> franjas) =>
        franjas.GroupBy(f => f.DiaSemana).Any(g => g.OrderBy(f => f.DesdeMin).Zip(g.OrderBy(f => f.DesdeMin).Skip(1)).Any(x => x.First.HastaMin > x.Second.DesdeMin));

    public async Task<List<TarifaDto>> TarifasAsync(Guid uid, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        return (await db.TarifasClub.AsNoTracking().Where(t => t.ComercioId == club.Id).OrderBy(t => t.Orden).ThenBy(t => t.DesdeMin).ToListAsync(ct)).Select(Dto).ToList();
    }

    /// <summary>Sustituye todas las tarifas del club. No toca las pistas: se aplican con <see cref="AplicarTarifasAsync"/>.</summary>
    public async Task<List<TarifaDto>> GuardarTarifasAsync(Guid uid, GuardarTarifasRequest r, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        if (r.Tarifas.Count > 30) throw NegocioException.Invalido("Demasiadas tarifas.");
        var nuevas = r.Tarifas.Select((t, i) =>
        {
            var nombre = Texto(t.Nombre, 60) ?? throw NegocioException.Invalido("Cada tarifa necesita un nombre.");
            var (d, h) = (Minutos(t.Desde), Minutos(t.Hasta));
            if (d >= h) throw NegocioException.Invalido($"En «{nombre}» la hora de fin debe ser posterior a la de inicio.");
            if (t.Dias is null || t.Dias.Length == 0 || t.Dias.Any(x => x is < 1 or > 7)) throw NegocioException.Invalido($"En «{nombre}» elige al menos un día.");
            Precio(t.PrecioHora);
            var deporte = string.IsNullOrWhiteSpace(t.Deporte) ? null : Deportes.Pista(t.Deporte) ?? throw NegocioException.Invalido($"En «{nombre}» el deporte no es válido.");
            return new TarifaClub
            {
                Id = Guid.NewGuid(), ComercioId = club.Id, Nombre = nombre, Dias = t.Dias.Distinct().Sum(x => 1 << (x - 1)),
                DesdeMin = d, HastaMin = h, PrecioHora = Math.Round(t.PrecioHora, 2), Disponible = t.Disponible, Orden = i, Deporte = deporte,
            };
        }).ToList();
        // Chocan las del mismo deporte entre sí, y las de «todos» entre sí. Una de un deporte manda sobre la de «todos» en ese deporte.
        if (nuevas.GroupBy(t => t.Deporte).Any(g => Solapan(Franjas(Guid.Empty, g))))
            throw NegocioException.Invalido("Hay tarifas que se solapan el mismo día para un mismo deporte.");
        db.TarifasClub.RemoveRange(await db.TarifasClub.Where(t => t.ComercioId == club.Id).ToListAsync(ct));
        db.TarifasClub.AddRange(nuevas);
        await db.SaveChangesAsync(ct);
        return nuevas.Select(Dto).ToList();
    }

    /// <summary>Pone en las pistas elegidas (o en todas) los horarios y precios de las tarifas, sustituyendo los que tuvieran. Devuelve cuántas pistas se han actualizado.</summary>
    public async Task<int> AplicarTarifasAsync(Guid uid, AplicarTarifasRequest r, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        var tarifas = await db.TarifasClub.AsNoTracking().Where(t => t.ComercioId == club.Id).ToListAsync(ct);
        if (tarifas.Count == 0) throw NegocioException.Invalido("Define alguna tarifa antes de aplicarla.");
        var pistas = await db.Pistas.Where(p => p.ComercioId == club.Id && (r.Pistas == null || r.Pistas.Count == 0 || r.Pistas.Contains(p.Id))).ToListAsync(ct);
        if (r.Pistas is { Count: > 0 } && pistas.Count != r.Pistas.Distinct().Count()) throw NegocioException.NoEncontrado("Alguna pista no existe.");
        var ids = pistas.Select(p => p.Id).ToList();
        db.FranjasPista.RemoveRange(await db.FranjasPista.Where(f => ids.Contains(f.PistaId)).ToListAsync(ct));
        foreach (var p in pistas)
        {
            // Cada pista recibe solo las tarifas de su deporte (y las de todos los deportes).
            var suyas = FranjasDe(p.Id, p.Deporte, tarifas);
            db.FranjasPista.AddRange(suyas);
            if (!suyas.Any(f => f.Disponible)) p.Activa = false;
        }
        await db.SaveChangesAsync(ct);
        return pistas.Count;
    }

    public async Task<List<ExcepcionDto>> ExcepcionesAsync(Guid uid, Guid pista, CancellationToken ct)
    {
        await MiPistaAsync(uid, pista, ct);
        var hoy = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime).AddDays(-1);
        return (await db.ExcepcionesPista.AsNoTracking().Where(e => e.PistaId == pista && e.Fecha >= hoy).OrderBy(e => e.Fecha).ThenBy(e => e.DesdeMin).ToListAsync(ct))
            .Select(e => new ExcepcionDto(e.Id, e.Fecha, Hora(e.DesdeMin), Hora(e.HastaMin), e.Disponible, e.PrecioHora, e.Motivo)).ToList();
    }

    public async Task<Guid> CrearExcepcionAsync(Guid uid, Guid pista, GuardarExcepcionRequest r, CancellationToken ct)
    {
        await MiPistaAsync(uid, pista, ct);
        var (d, h) = (Minutos(r.Desde ?? "00:00"), Minutos(r.Hasta ?? "24:00"));
        if (d >= h) throw NegocioException.Invalido("La hora de fin debe ser posterior a la de inicio.");
        if (r.PrecioHora is { } precio) Precio(precio);
        var e = new ExcepcionPista { Id = Guid.NewGuid(), PistaId = pista, Fecha = r.Fecha, DesdeMin = d, HastaMin = h, Disponible = r.Disponible, PrecioHora = r.PrecioHora, Motivo = Texto(r.Motivo, 120) };
        db.ExcepcionesPista.Add(e);
        await db.SaveChangesAsync(ct);
        return e.Id;
    }

    public async Task EliminarExcepcionAsync(Guid uid, Guid pista, Guid id, CancellationToken ct)
    {
        await MiPistaAsync(uid, pista, ct);
        var e = await db.ExcepcionesPista.FirstOrDefaultAsync(x => x.Id == id && x.PistaId == pista, ct) ?? throw NegocioException.NoEncontrado("Excepción no encontrada.");
        db.ExcepcionesPista.Remove(e);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Reservas ─────────
    public async Task<List<ClubReservaDto>> ReservasAsync(Guid uid, DateTimeOffset desde, DateTimeOffset hasta, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        var (d, h) = (desde.ToUniversalTime(), hasta.ToUniversalTime());
        var filas = await (from r in db.Reservas.AsNoTracking()
                           join u in db.Usuarios.AsNoTracking() on r.UsuarioId equals u.Id
                           where r.Pista.ComercioId == club.Id && r.Inicio >= d && r.Inicio < h
                           orderby r.Inicio
                           select new { r, Pista = r.Pista.Nombre, u.Nombre, u.Apodo }).ToListAsync(ct);
        return filas.Select(x => new ClubReservaDto(x.r.Id, x.r.PistaId, x.Pista, x.r.Inicio, x.r.Fin, x.r.Precio, x.r.Origen.ToCodigo(),
            x.r.Origen == OrigenReserva.Club ? x.r.NombreCliente : x.Apodo ?? x.Nombre ?? "Jugador")).ToList();
    }

    /// <summary>Reserva apuntada por el club (teléfono o mostrador).</summary>
    public async Task<Guid> ReservarAsync(Guid uid, ClubReservarRequest req, CancellationToken ct)
    {
        await MiPistaAsync(uid, req.PistaId, ct);
        var cliente = Texto(req.NombreCliente, 120) ?? throw NegocioException.Invalido("Indica a nombre de quién es la reserva.");
        var r = await Disponibilidad.PrepararReservaAsync(db, req.PistaId, uid, req.Inicio, clock.GetUtcNow(), ct);
        (r.Origen, r.NombreCliente) = (OrigenReserva.Club, cliente);
        db.Reservas.Add(r);
        try { await db.SaveChangesAsync(ct); }
        catch (DbUpdateException) { throw NegocioException.Conflicto("HORA_RESERVADA", "Esa hora ya está reservada."); }
        return r.Id;
    }

    public async Task CancelarReservaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var club = await MiClubAsync(uid, ct);
        var r = await db.Reservas.Include(x => x.Bloques).Include(x => x.Pista).FirstOrDefaultAsync(x => x.Id == id && x.Pista.ComercioId == club.Id, ct)
            ?? throw NegocioException.NoEncontrado("Reserva no encontrada.");
        if (r.Fin <= clock.GetUtcNow()) throw NegocioException.Conflicto("RESERVA_PASADA", "No puedes cancelar una reserva que ya ha terminado.");
        if (r.Origen == OrigenReserva.App)
            await avisos.AvisarAsync(r.UsuarioId, Notificador.Tipos.ReservaCancelada, "Reserva cancelada", $"{club.Nombre} - {r.Pista.Nombre}, {Notificador.Cuando(r.Inicio)}",
                new Dictionary<string, object?> { ["ruta"] = "reservas" }, uid, ct);
        db.Reservas.Remove(r);
        await db.SaveChangesAsync(ct);
    }
}

/// <summary>Los deportes de una pista, como se guardan.</summary>
public static class Deportes
{
    public static string? Pista(string? texto) => (texto ?? "").Trim().ToLowerInvariant().Replace('á', 'a') switch
    {
        "tenis" => "Tenis", "padel" => "Pádel", "pickleball" => "Pickleball", _ => null,
    };
}
