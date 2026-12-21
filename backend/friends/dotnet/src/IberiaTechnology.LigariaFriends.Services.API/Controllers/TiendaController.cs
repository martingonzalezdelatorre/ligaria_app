using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Tienda;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Store para jugadores: comercios, catálogo, reservas de pista y pedidos.</summary>
[ApiController, Authorize]
[Route("api/store")]
public class StoreController(TiendaService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("comercios")] public Task<List<ComercioDto>> Comercios(CancellationToken ct) => svc.ComerciosAsync(ct);
    [HttpGet("comercios/{id:guid}/productos")] public Task<List<ProductoDto>> Productos(Guid id, CancellationToken ct) => svc.ProductosAsync(id, ct);
    [HttpGet("comercios/{id:guid}/pistas")] public Task<List<PistaDto>> Pistas(Guid id, CancellationToken ct) => svc.PistasAsync(id, ct);

    /// <summary>Horas ya reservadas de una pista entre <c>desde</c> (incluida) y <c>hasta</c> (excluida).</summary>
    /// <summary>Turnos de una pista, con su precio y estado, desde <c>fecha</c> (hora local del club).</summary>
    [HttpGet("pistas/{id:guid}/disponibilidad")]
    public Task<List<IberiaTechnology.LigariaFriends.Services.Application.Clubes.TurnoDto>> Disponibilidad(Guid id, [FromQuery] DateOnly fecha, [FromQuery] int dias = 1, CancellationToken ct = default) => svc.DisponibilidadAsync(id, fecha, dias, ct);

    [HttpGet("pistas/{id:guid}/ocupadas")]
    public Task<List<DateTimeOffset>> Ocupadas(Guid id, [FromQuery] DateTimeOffset desde, [FromQuery] DateTimeOffset hasta, CancellationToken ct) => svc.OcupadasAsync(id, desde, hasta, ct);

    [HttpPost("reservas")] public async Task<IActionResult> Reservar(ReservarRequest r, CancellationToken ct) => Ok(new { id = await svc.ReservarAsync(Uid, r.PistaId, r.Inicio, ct) });
    [HttpGet("reservas")] public Task<List<ReservaDto>> MisReservas(CancellationToken ct) => svc.MisReservasAsync(Uid, ct);
    [HttpDelete("reservas/{id:guid}")] public async Task<IActionResult> Cancelar(Guid id, CancellationToken ct) { await svc.CancelarReservaAsync(Uid, id, ct); return NoContent(); }

    [HttpPost("pedidos")] public async Task<IActionResult> Solicitar(SolicitarPedidoRequest r, CancellationToken ct) => Ok(new { id = await svc.SolicitarAsync(Uid, r.ProductoId, r.Cantidad, r.Nota, ct) });
    [HttpGet("pedidos")] public Task<List<PedidoDto>> MisPedidos(CancellationToken ct) => svc.MisPedidosAsync(Uid, ct);

    /// <summary>El cliente cancela su pedido pendiente; la tienda lo confirma, rechaza o entrega.</summary>
    [HttpPut("pedidos/{id:guid}/estado")]
    public async Task<IActionResult> Estado(Guid id, CambiarEstadoPedidoRequest r, CancellationToken ct) { await svc.CambiarEstadoAsync(Uid, id, r.Estado, ct); return NoContent(); }
}

/// <summary>Perfil Tienda: su comercio, su catálogo, sus pistas y los pedidos que recibe.</summary>
[ApiController, Authorize]
[Route("api/mi-tienda")]
public class MiTiendaController(TiendaService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet] public Task<ComercioDto> Mia(CancellationToken ct) => svc.MiTiendaAsync(Uid, ct);
    [HttpPut] public Task<ComercioDto> Actualizar(ActualizarComercioRequest r, CancellationToken ct) => svc.ActualizarTiendaAsync(Uid, r, ct);

    [HttpGet("productos")] public Task<List<ProductoDto>> Productos(CancellationToken ct) => svc.MisProductosAsync(Uid, ct);
    [HttpPost("productos")] public async Task<IActionResult> CrearProducto(GuardarProductoRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearProductoAsync(Uid, r, ct) });
    [HttpPut("productos/{id:guid}")] public async Task<IActionResult> ActualizarProducto(Guid id, GuardarProductoRequest r, CancellationToken ct) { await svc.ActualizarProductoAsync(Uid, id, r, ct); return NoContent(); }
    [HttpDelete("productos/{id:guid}")] public async Task<IActionResult> EliminarProducto(Guid id, CancellationToken ct) { await svc.EliminarProductoAsync(Uid, id, ct); return NoContent(); }

    [HttpGet("pedidos")] public Task<List<PedidoDto>> Pedidos(CancellationToken ct) => svc.PedidosRecibidosAsync(Uid, ct);

    [HttpPost("pistas")] public async Task<IActionResult> CrearPista(GuardarPistaRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearPistaAsync(Uid, r, ct) });
    [HttpPut("pistas/{id:guid}")] public async Task<IActionResult> ActualizarPista(Guid id, GuardarPistaRequest r, CancellationToken ct) { await svc.ActualizarPistaAsync(Uid, id, r, ct); return NoContent(); }
    [HttpDelete("pistas/{id:guid}")] public async Task<IActionResult> EliminarPista(Guid id, CancellationToken ct) { await svc.EliminarPistaAsync(Uid, id, ct); return NoContent(); }
}
