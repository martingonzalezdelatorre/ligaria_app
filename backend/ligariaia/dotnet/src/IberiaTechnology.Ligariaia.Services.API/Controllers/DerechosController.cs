using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Derechos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Derechos sobre los datos personales y datos de la cuenta y de la organización.</summary>
[ApiController, Authorize]
[Route("api")]
public class DerechosController(DerechosService derechos, CuentaService cuenta) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    // ── Consentimiento del tutor ──
    [HttpGet("consentimientos")]
    public Task<List<ConsentimientoDto>> Consentimientos([FromQuery] Guid? organizacion, CancellationToken ct) => derechos.ConsentimientosAsync(Uid, organizacion, ct);

    [HttpPut("jugadores/{id:guid}/consentimiento")]
    public async Task<IActionResult> Dar(Guid id, CancellationToken ct) { await derechos.DarConsentimientoAsync(Uid, id, ct); return NoContent(); }

    [HttpDelete("jugadores/{id:guid}/consentimiento")]
    public async Task<IActionResult> Retirar(Guid id, CancellationToken ct) { await derechos.RetirarConsentimientoAsync(Uid, id, ct); return NoContent(); }

    // ── Acceso, portabilidad y supresión ──
    [HttpGet("mis-datos")]
    public Task<Dictionary<string, object?>> Exportar([FromQuery] Guid? jugador, CancellationToken ct) => derechos.ExportarAsync(Uid, jugador, ct);

    [HttpDelete("jugadores/{id:guid}/datos")]
    public async Task<IActionResult> Anonimizar(Guid id, CancellationToken ct) { await derechos.AnonimizarJugadorAsync(Uid, id, ct); return NoContent(); }

    [HttpDelete("mi-cuenta")]
    public async Task<IActionResult> EliminarCuenta(CancellationToken ct) { await derechos.EliminarMiCuentaAsync(Uid, ct); return NoContent(); }

    // ── Cuenta y organización ──
    [HttpGet("mi-perfil")]
    public Task<PerfilDto> Perfil(CancellationToken ct) => cuenta.PerfilAsync(Uid, ct);

    [HttpPut("mi-perfil")]
    public async Task<IActionResult> GuardarPerfil(GuardarPerfilRequest req, CancellationToken ct) { await cuenta.GuardarPerfilAsync(Uid, req, ct); return NoContent(); }

    [HttpGet("organizaciones/{org:guid}")]
    public Task<OrganizacionDto> Organizacion(Guid org, CancellationToken ct) => cuenta.OrganizacionAsync(Uid, org, ct);

    [HttpPut("organizaciones/{org:guid}")]
    public async Task<IActionResult> GuardarOrganizacion(Guid org, GuardarOrganizacionRequest req, CancellationToken ct) { await cuenta.GuardarOrganizacionAsync(Uid, org, req, ct); return NoContent(); }
}
