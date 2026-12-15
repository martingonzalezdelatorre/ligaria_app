using IberiaTechnology.Ligariaia.Services.Application.Presentacion;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Formularios de la web pública (sin sesión).</summary>
[ApiController, AllowAnonymous]
[Route("api/publico")]
[EnableRateLimiting("publico")]
public class PublicoController(PresentacionService svc) : ControllerBase
{
    [HttpPost("solicitudes-presentacion")]
    public async Task<IActionResult> Solicitar(SolicitarPresentacionRequest r, CancellationToken ct)
    {
        await svc.SolicitarAsync(r, ct);
        return NoContent();
    }
}
