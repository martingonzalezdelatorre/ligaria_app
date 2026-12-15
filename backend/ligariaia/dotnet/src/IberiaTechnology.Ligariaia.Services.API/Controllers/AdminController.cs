using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Admin;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Administración de la plataforma (solo el rol ADMINISTRADOR).</summary>
[ApiController, Authorize]
[Route("api/admin")]
public class AdminController(AdminOrganizacionesService svc, IberiaTechnology.Ligariaia.Services.Application.Presentacion.PresentacionService presentacion) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("organizaciones")]
    public Task<List<OrganizacionAdminDto>> Organizaciones(CancellationToken ct) => svc.ListarAsync(Uid, ct);

    [HttpGet("solicitudes-presentacion")]
    public Task<List<IberiaTechnology.Ligariaia.Services.Application.Presentacion.SolicitudPresentacionDto>> Solicitudes(CancellationToken ct) => presentacion.ListarAsync(Uid, ct);

    [HttpPost("organizaciones")]
    public async Task<IActionResult> Crear(CrearOrganizacionRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearAsync(Uid, r, ct) });
}
