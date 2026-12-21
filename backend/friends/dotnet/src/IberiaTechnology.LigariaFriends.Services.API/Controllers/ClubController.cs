using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Clubes;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Web del club: su ficha, pistas, horarios y precios, excepciones y reservas.</summary>
[ApiController, Authorize]
[Route("api/mi-club")]
public class MiClubController(ClubService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet] public Task<ClubDto> Mio(CancellationToken ct) => svc.MioAsync(Uid, ct);
    [HttpPut] public Task<ClubDto> Actualizar(GuardarClubRequest r, CancellationToken ct) => svc.ActualizarAsync(Uid, r, ct);

    [HttpGet("tarifas")] public Task<List<TarifaDto>> Tarifas(CancellationToken ct) => svc.TarifasAsync(Uid, ct);
    [HttpPut("tarifas")] public Task<List<TarifaDto>> GuardarTarifas(GuardarTarifasRequest r, CancellationToken ct) => svc.GuardarTarifasAsync(Uid, r, ct);
    [HttpPost("tarifas/aplicar")] public async Task<IActionResult> AplicarTarifas(AplicarTarifasRequest r, CancellationToken ct) => Ok(new { pistas = await svc.AplicarTarifasAsync(Uid, r, ct) });

    [HttpGet("pistas")] public Task<List<ClubPistaDto>> Pistas(CancellationToken ct) => svc.PistasAsync(Uid, ct);
    [HttpPost("pistas")] public async Task<IActionResult> CrearPista(GuardarClubPistaRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearPistaAsync(Uid, r, ct) });
    [HttpPut("pistas/{id:guid}")] public async Task<IActionResult> ActualizarPista(Guid id, GuardarClubPistaRequest r, CancellationToken ct) { await svc.ActualizarPistaAsync(Uid, id, r, ct); return NoContent(); }
    [HttpDelete("pistas/{id:guid}")] public async Task<IActionResult> EliminarPista(Guid id, CancellationToken ct) { await svc.EliminarPistaAsync(Uid, id, ct); return NoContent(); }

    [HttpGet("pistas/{id:guid}/franjas")] public Task<List<FranjaDto>> Franjas(Guid id, CancellationToken ct) => svc.FranjasAsync(Uid, id, ct);
    [HttpPut("pistas/{id:guid}/franjas")] public async Task<IActionResult> GuardarFranjas(Guid id, List<FranjaDto> franjas, CancellationToken ct) { await svc.GuardarFranjasAsync(Uid, id, franjas, ct); return NoContent(); }

    [HttpGet("pistas/{id:guid}/excepciones")] public Task<List<ExcepcionDto>> Excepciones(Guid id, CancellationToken ct) => svc.ExcepcionesAsync(Uid, id, ct);
    [HttpPost("pistas/{id:guid}/excepciones")] public async Task<IActionResult> CrearExcepcion(Guid id, GuardarExcepcionRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearExcepcionAsync(Uid, id, r, ct) });
    [HttpDelete("pistas/{id:guid}/excepciones/{excepcion:guid}")] public async Task<IActionResult> EliminarExcepcion(Guid id, Guid excepcion, CancellationToken ct) { await svc.EliminarExcepcionAsync(Uid, id, excepcion, ct); return NoContent(); }

    [HttpGet("reservas")] public Task<List<ClubReservaDto>> Reservas([FromQuery] DateTimeOffset desde, [FromQuery] DateTimeOffset hasta, CancellationToken ct) => svc.ReservasAsync(Uid, desde, hasta, ct);
    [HttpPost("reservas")] public async Task<IActionResult> Reservar(ClubReservarRequest r, CancellationToken ct) => Ok(new { id = await svc.ReservarAsync(Uid, r, ct) });
    [HttpDelete("reservas/{id:guid}")] public async Task<IActionResult> Cancelar(Guid id, CancellationToken ct) { await svc.CancelarReservaAsync(Uid, id, ct); return NoContent(); }
}
