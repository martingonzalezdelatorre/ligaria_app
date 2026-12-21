using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Clubes;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Tienda;

/// <summary>Store: comercios, catálogo, reserva de pistas y pedidos. Reemplaza a las vistas y RPC <c>reservar_pista</c>, <c>pistas_ocupadas</c>, <c>solicitar_pedido</c>, <c>pedidos_recibidos</c> y <c>cambiar_estado_pedido</c>.</summary>
public sealed class TiendaService(IAppDbContext db, TimeProvider clock)
{
    private readonly Notificador avisos = new(db, clock);

    private static ComercioDto Dto(Comercio c) => new(c.Id, c.Nombre, c.Tipo.ToCodigo(), c.Descripcion, c.Ciudad, c.Direccion, c.Latitud, c.Longitud, c.Telefono);
    private static ProductoDto Dto(Producto p) => new(p.Id, p.ComercioId, p.Nombre, p.Precio, p.Categoria, p.Descripcion, p.ImagenUrl);
    private static PistaDto Dto(Pista p) => new(p.Id, p.ComercioId, p.Nombre, p.Deporte, p.PrecioHora, p.Cubierta, p.DuracionMin, p.Latitud, p.Longitud);
    private static string? Vacio(string? v) => string.IsNullOrWhiteSpace(v) ? null : v.Trim();

    // ───────── Catálogo (lo ve cualquier usuario con sesión) ─────────
    public async Task<List<ComercioDto>> ComerciosAsync(CancellationToken ct) =>
        (await db.Comercios.AsNoTracking()
            .Where(c => c.Tipo != ComercioTipo.Club || db.Pistas.Any(p => p.ComercioId == c.Id && p.Activa))   // un club sin pistas publicadas no se enseña
            .OrderBy(c => c.Nombre).ToListAsync(ct)).Select(Dto).ToList();

    public async Task<List<ProductoDto>> ProductosAsync(Guid comercio, CancellationToken ct) =>
        (await db.Productos.AsNoTracking().Where(p => p.ComercioId == comercio).OrderBy(p => p.Nombre).ToListAsync(ct)).Select(Dto).ToList();

    public async Task<List<PistaDto>> PistasAsync(Guid comercio, CancellationToken ct) =>
        (await db.Pistas.AsNoTracking().Where(p => p.ComercioId == comercio && p.Activa).OrderBy(p => p.Nombre).ToListAsync(ct)).Select(Dto).ToList();

    // ───────── Reservas de pista ─────────
    /// <summary>Horas en punto ocupadas de una pista en el intervalo [desde, hasta). La usa la app anterior a las franjas.</summary>
    public async Task<List<DateTimeOffset>> OcupadasAsync(Guid pista, DateTimeOffset desde, DateTimeOffset hasta, CancellationToken ct)
    {
        var (d, h) = (desde.ToUniversalTime(), hasta.ToUniversalTime());
        var bloques = await db.ReservaBloques.AsNoTracking().Where(b => b.PistaId == pista && b.Inicio >= d && b.Inicio < h).Select(b => b.Inicio).ToListAsync(ct);
        return bloques.Select(b => b.AddMinutes(-b.Minute)).Distinct().Order().ToList();
    }

    public async Task<List<TurnoDto>> DisponibilidadAsync(Guid pista, DateOnly fecha, int dias, CancellationToken ct) =>
        await Disponibilidad.CalcularAsync(db, pista, fecha, dias, clock.GetUtcNow(), ct);

    public async Task<Guid> ReservarAsync(Guid uid, Guid pista, DateTimeOffset inicio, CancellationToken ct)
    {
        var r = await Disponibilidad.PrepararReservaAsync(db, pista, uid, inicio, clock.GetUtcNow(), ct);
        inicio = r.Inicio;
        db.Reservas.Add(r);
        var info = await db.Pistas.AsNoTracking().Where(x => x.Id == pista).Select(x => new { x.Nombre, Club = x.Comercio.Nombre, x.Comercio.OwnerId }).FirstAsync(ct);
        await avisos.AvisarAsync(info.OwnerId, Notificador.Tipos.ReservaNueva, "Nueva reserva", $"{info.Club} - {info.Nombre}, {Notificador.Cuando(inicio)}", new Dictionary<string, object?> { ["ruta"] = "reservas", ["reserva_id"] = r.Id }, uid, ct);
        try { await db.SaveChangesAsync(ct); }
        catch (DbUpdateException) { throw NegocioException.Conflicto("HORA_RESERVADA", "Esa hora ya está reservada."); }   // carrera: otra reserva entró entre medias
        return r.Id;
    }

    public async Task<List<ReservaDto>> MisReservasAsync(Guid uid, CancellationToken ct) =>
        await db.Reservas.AsNoTracking().Where(r => r.UsuarioId == uid && r.Origen == OrigenReserva.App).OrderBy(r => r.Inicio)
            .Select(r => new ReservaDto(r.Id, r.Pista.Nombre, r.Pista.Comercio.Nombre, r.Inicio, r.Precio, r.Fin,
                r.Pista.Latitud ?? r.Pista.Comercio.Latitud, r.Pista.Longitud ?? r.Pista.Comercio.Longitud,
                r.Pista.Latitud == null ? r.Pista.Comercio.Direccion : null)).ToListAsync(ct);

    /// <summary>Solo puedes cancelar tus reservas que aún no han empezado.</summary>
    public async Task CancelarReservaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var r = await db.Reservas.Include(x => x.Bloques).FirstOrDefaultAsync(x => x.Id == id && x.UsuarioId == uid && x.Origen == OrigenReserva.App, ct) ?? throw NegocioException.NoEncontrado("Reserva no encontrada.");
        if (r.Inicio <= clock.GetUtcNow()) throw NegocioException.Conflicto("RESERVA_PASADA", "No puedes cancelar una reserva que ya ha empezado.");
        db.Reservas.Remove(r);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Pedidos del cliente ─────────
    public async Task<Guid> SolicitarAsync(Guid uid, Guid producto, int cantidad, string? nota, CancellationToken ct)
    {
        if (cantidad is < 1 or > 99) throw NegocioException.Invalido("La cantidad debe estar entre 1 y 99.");
        var p = await db.Productos.AsNoTracking().FirstOrDefaultAsync(x => x.Id == producto, ct) ?? throw NegocioException.NoEncontrado("El producto no existe.");
        var n = Vacio(nota);
        if (n is { Length: > 500 }) throw NegocioException.Invalido("La nota es demasiado larga.");
        var ped = new Pedido { Id = Guid.NewGuid(), ComercioId = p.ComercioId, ProductoId = p.Id, UsuarioId = uid, ProductoNombre = p.Nombre, Cantidad = cantidad, PrecioUnitario = p.Precio, Nota = n, CreatedAt = clock.GetUtcNow(), UpdatedAt = clock.GetUtcNow() };
        db.Pedidos.Add(ped);
        var due = await db.Comercios.AsNoTracking().Where(c => c.Id == p.ComercioId).Select(c => new { c.OwnerId, c.Nombre }).FirstAsync(ct);
        await avisos.AvisarAsync(due.OwnerId, Notificador.Tipos.PedidoNuevo, "Nuevo pedido", $"{p.Nombre} x{cantidad} en {due.Nombre}", new Dictionary<string, object?> { ["ruta"] = "pedidos_recibidos", ["pedido_id"] = ped.Id }, uid, ct);
        await db.SaveChangesAsync(ct);
        return ped.Id;
    }

    public async Task<List<PedidoDto>> MisPedidosAsync(Guid uid, CancellationToken ct)
    {
        var f = await db.Pedidos.AsNoTracking().Where(p => p.UsuarioId == uid).OrderByDescending(p => p.CreatedAt).Select(p => new { p, Comercio = p.Comercio.Nombre }).ToListAsync(ct);
        return f.Select(x => new PedidoDto(x.p.Id, x.Comercio, x.p.ProductoNombre, x.p.Cantidad, x.p.PrecioUnitario, x.p.Nota, x.p.Estado.ToCodigo(), x.p.CreatedAt, null, null)).ToList();
    }

    /// <summary>La tienda confirma, rechaza o entrega un pedido abierto; el cliente solo cancela los suyos pendientes.</summary>
    public async Task CambiarEstadoAsync(Guid uid, Guid pedido, string? estado, CancellationToken ct)
    {
        var nuevo = CodigosParse.DeCodigo<PedidoEstado>(estado) ?? throw NegocioException.Invalido("Estado de pedido no válido.");
        var p = await db.Pedidos.FirstOrDefaultAsync(x => x.Id == pedido, ct) ?? throw NegocioException.NoEncontrado("El pedido no existe.");
        if (await db.Comercios.AnyAsync(c => c.Id == p.ComercioId && c.OwnerId == uid, ct))
        {
            if (nuevo is not (PedidoEstado.Confirmado or PedidoEstado.Rechazado or PedidoEstado.Entregado)) throw NegocioException.Invalido("Estado no válido para la tienda.");
            if (p.Estado is PedidoEstado.Cancelado or PedidoEstado.Rechazado or PedidoEstado.Entregado) throw NegocioException.Conflicto("PEDIDO_CERRADO", "El pedido ya está cerrado.");
        }
        else if (p.UsuarioId == uid)
        {
            if (nuevo != PedidoEstado.Cancelado || p.Estado != PedidoEstado.Pendiente) throw NegocioException.Conflicto("SOLO_PENDIENTES", "Solo puedes cancelar pedidos pendientes.");
        }
        else throw NegocioException.Prohibido("No tienes acceso a este pedido.");
        p.Estado = nuevo;
        var comercio = await db.Comercios.AsNoTracking().Where(c => c.Id == p.ComercioId).Select(c => new { c.OwnerId, c.Nombre }).FirstAsync(ct);
        var resumen = $"{p.ProductoNombre} x{p.Cantidad} en {comercio.Nombre}";
        if (nuevo == PedidoEstado.Cancelado)
            await avisos.AvisarAsync(comercio.OwnerId, Notificador.Tipos.PedidoCancelado, "Pedido cancelado", resumen, new Dictionary<string, object?> { ["ruta"] = "pedidos_recibidos", ["pedido_id"] = p.Id }, uid, ct);
        else
            await avisos.AvisarAsync(p.UsuarioId, Notificador.Tipos.PedidoEstado, "Tu pedido está " + nuevo.ToCodigo().ToLowerInvariant(), resumen, new Dictionary<string, object?> { ["ruta"] = "mis_pedidos", ["pedido_id"] = p.Id }, uid, ct);
        await db.SaveChangesAsync(ct);
    }

    // ───────── Perfil Tienda ─────────
    private async Task<Comercio> MiComercioAsync(Guid uid, bool soloTienda, CancellationToken ct)
    {
        var q = db.Comercios.Where(c => c.OwnerId == uid);
        if (soloTienda) q = q.Where(c => c.Tipo == ComercioTipo.Tienda);
        return await q.OrderBy(c => c.CreatedAt).FirstOrDefaultAsync(ct) ?? throw NegocioException.NoEncontrado("Tu cuenta no tiene una tienda asociada.");
    }

    public async Task<ComercioDto> MiTiendaAsync(Guid uid, CancellationToken ct) => Dto(await MiComercioAsync(uid, true, ct));

    public async Task<ComercioDto> ActualizarTiendaAsync(Guid uid, ActualizarComercioRequest r, CancellationToken ct)
    {
        var c = await MiComercioAsync(uid, true, ct);
        var nombre = (r.Nombre ?? "").Trim();
        if (nombre.Length is < 1 or > 160) throw NegocioException.Invalido("El nombre debe tener entre 1 y 160 caracteres.");
        var desc = Vacio(r.Descripcion); var ciudad = Vacio(r.Ciudad);
        if (desc is { Length: > 1000 } || ciudad is { Length: > 120 }) throw NegocioException.Invalido("Algún dato es demasiado largo.");
        (c.Nombre, c.Descripcion, c.Ciudad) = (nombre, desc, ciudad);
        await db.SaveChangesAsync(ct);
        return Dto(c);
    }

    public async Task<List<ProductoDto>> MisProductosAsync(Guid uid, CancellationToken ct) =>
        await ProductosAsync((await MiComercioAsync(uid, true, ct)).Id, ct);

    private static void Validar(GuardarProductoRequest r, out string nombre)
    {
        nombre = (r.Nombre ?? "").Trim();
        if (nombre.Length is < 1 or > 160) throw NegocioException.Invalido("El nombre debe tener entre 1 y 160 caracteres.");
        if (r.Precio is < 0 or > 99_999_999m) throw NegocioException.Invalido("El precio no es válido.");
        if (Vacio(r.Categoria) is { Length: > 80 } || Vacio(r.Descripcion) is { Length: > 1000 }) throw NegocioException.Invalido("Algún dato es demasiado largo.");
        if (Vacio(r.ImagenUrl) is { } u && (u.Length > 500 || !Uri.TryCreate(u, UriKind.Absolute, out var uri) || uri.Scheme is not ("http" or "https")))
            throw NegocioException.Invalido("La imagen debe ser un enlace http o https.");
    }

    public async Task<Guid> CrearProductoAsync(Guid uid, GuardarProductoRequest r, CancellationToken ct)
    {
        var c = await MiComercioAsync(uid, true, ct);
        Validar(r, out var nombre);
        var p = new Producto { Id = Guid.NewGuid(), ComercioId = c.Id, Nombre = nombre, Precio = Math.Round(r.Precio, 2), Categoria = Vacio(r.Categoria), Descripcion = Vacio(r.Descripcion), ImagenUrl = Vacio(r.ImagenUrl), CreatedAt = clock.GetUtcNow() };
        db.Productos.Add(p);
        await db.SaveChangesAsync(ct);
        return p.Id;
    }

    private async Task<Producto> MiProductoAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var c = await MiComercioAsync(uid, true, ct);
        return await db.Productos.FirstOrDefaultAsync(p => p.Id == id && p.ComercioId == c.Id, ct) ?? throw NegocioException.NoEncontrado("Producto no encontrado.");
    }

    public async Task ActualizarProductoAsync(Guid uid, Guid id, GuardarProductoRequest r, CancellationToken ct)
    {
        var p = await MiProductoAsync(uid, id, ct);
        Validar(r, out var nombre);
        (p.Nombre, p.Precio, p.Categoria, p.Descripcion, p.ImagenUrl) = (nombre, Math.Round(r.Precio, 2), Vacio(r.Categoria), Vacio(r.Descripcion), Vacio(r.ImagenUrl));
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Los pedidos ya hechos se conservan (con el nombre y precio de entonces), solo se desvinculan del producto.</summary>
    public async Task EliminarProductoAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var p = await MiProductoAsync(uid, id, ct);
        foreach (var ped in await db.Pedidos.Where(x => x.ProductoId == id).ToListAsync(ct)) ped.ProductoId = null;
        db.Productos.Remove(p);
        await db.SaveChangesAsync(ct);
    }

    public async Task<List<PedidoDto>> PedidosRecibidosAsync(Guid uid, CancellationToken ct)
    {
        var f = await db.Pedidos.AsNoTracking().Where(p => p.Comercio.OwnerId == uid).OrderByDescending(p => p.CreatedAt)
            .Select(p => new { p, Comercio = p.Comercio.Nombre, p.Usuario.Nombre, p.Usuario.Apodo, p.Usuario.Email }).ToListAsync(ct);
        return f.Select(x => new PedidoDto(x.p.Id, x.Comercio, x.p.ProductoNombre, x.p.Cantidad, x.p.PrecioUnitario, x.p.Nota, x.p.Estado.ToCodigo(), x.p.CreatedAt,
            !string.IsNullOrWhiteSpace(x.Nombre) ? x.Nombre : !string.IsNullOrWhiteSpace(x.Apodo) ? x.Apodo : "Jugador", x.Email)).ToList();
    }

    // ───────── Pistas del club (las gestiona el dueño del comercio) ─────────
    private static void Validar(GuardarPistaRequest r, out string nombre, out string deporte)
    {
        nombre = (r.Nombre ?? "").Trim(); deporte = Deportes.Pista(Vacio(r.Deporte) ?? "Pádel") ?? "";
        if (nombre.Length is < 1 or > 120 || deporte.Length == 0) throw NegocioException.Invalido("El nombre y el deporte no son válidos.");
        if (r.PrecioHora is < 0 or > 99_999_999m) throw NegocioException.Invalido("El precio por hora no es válido.");
    }

    public async Task<Guid> CrearPistaAsync(Guid uid, GuardarPistaRequest r, CancellationToken ct)
    {
        var c = await MiComercioAsync(uid, false, ct);
        Validar(r, out var nombre, out var deporte);
        var p = new Pista { Id = Guid.NewGuid(), ComercioId = c.Id, Nombre = nombre, Deporte = deporte, Cubierta = r.Cubierta, PrecioHora = Math.Round(r.PrecioHora, 2), CreatedAt = clock.GetUtcNow() };
        db.Pistas.Add(p);
        await db.SaveChangesAsync(ct);
        return p.Id;
    }

    private async Task<Pista> MiPistaAsync(Guid uid, Guid id, CancellationToken ct) =>
        await db.Pistas.FirstOrDefaultAsync(p => p.Id == id && p.Comercio.OwnerId == uid, ct) ?? throw NegocioException.NoEncontrado("Pista no encontrada.");

    public async Task ActualizarPistaAsync(Guid uid, Guid id, GuardarPistaRequest r, CancellationToken ct)
    {
        var p = await MiPistaAsync(uid, id, ct);
        Validar(r, out var nombre, out var deporte);
        (p.Nombre, p.Deporte, p.Cubierta, p.PrecioHora) = (nombre, deporte, r.Cubierta, Math.Round(r.PrecioHora, 2));
        await db.SaveChangesAsync(ct);
    }

    public async Task EliminarPistaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        db.Pistas.Remove(await MiPistaAsync(uid, id, ct));     // sus reservas se borran en cascada
        await db.SaveChangesAsync(ct);
    }
}
