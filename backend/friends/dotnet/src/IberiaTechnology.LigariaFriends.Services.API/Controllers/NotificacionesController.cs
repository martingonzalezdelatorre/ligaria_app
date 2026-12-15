using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Bandeja de avisos del usuario y sus preferencias.</summary>
[ApiController, Authorize]
[Route("api/notificaciones")]
public class NotificacionesController(NotificacionesService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet]
    public Task<List<NotificacionDto>> Listar([FromQuery] int limite = 50, CancellationToken ct = default) => svc.ListarAsync(Uid, limite, ct);

    [HttpPut("{id:guid}/leida")]
    public async Task<IActionResult> Leida(Guid id, CancellationToken ct) { await svc.MarcarLeidaAsync(Uid, id, ct); return NoContent(); }

    [HttpPut("leidas")]
    public async Task<IActionResult> TodasLeidas(CancellationToken ct) { await svc.MarcarTodasLeidasAsync(Uid, ct); return NoContent(); }

    [HttpGet("preferencias")]
    public Task<List<PreferenciaDto>> Preferencias(CancellationToken ct) => svc.PreferenciasAsync(Uid, ct);

    [HttpPut("preferencias/{tipo}")]
    public async Task<IActionResult> GuardarPreferencia(string tipo, GuardarPreferenciaRequest r, CancellationToken ct) { await svc.GuardarPreferenciaAsync(Uid, tipo, r, ct); return NoContent(); }
}
