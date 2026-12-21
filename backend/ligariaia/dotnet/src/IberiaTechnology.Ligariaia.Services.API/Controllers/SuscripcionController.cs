using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Suscripciones;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Suscripción de las organizaciones: consulta propia y gestión por el administrador de la plataforma.</summary>
[ApiController, Authorize]
[Route("api")]
public class SuscripcionController(SuscripcionService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    /// <summary>Estado de la suscripción de cada organización del usuario (para el aviso de prueba o de solo lectura).</summary>
    [HttpGet("suscripcion/mia")]
    public Task<List<SuscripcionDto>> Mias(CancellationToken ct) => svc.MisSuscripcionesAsync(Uid, ct);

    [HttpGet("admin/suscripciones")]
    public Task<ResumenSuscripciones> Resumen(CancellationToken ct) => svc.ResumenAsync(Uid, ct);

    [HttpPut("admin/organizaciones/{org:guid}/suscripcion")]
    public async Task<IActionResult> Cambiar(Guid org, CambiarSuscripcionRequest r, CancellationToken ct)
    { await svc.CambiarAsync(Uid, org, r, ct); return NoContent(); }

    [HttpGet("admin/organizaciones/{org:guid}/pagos")]
    public Task<List<PagoDto>> Pagos(Guid org, CancellationToken ct) => svc.PagosAsync(Uid, org, ct);

    [HttpPost("admin/organizaciones/{org:guid}/pagos")]
    public async Task<PagoDto> RegistrarPago(Guid org, RegistrarPagoRequest r, CancellationToken ct) => await svc.RegistrarPagoAsync(Uid, org, r, ct);
}
