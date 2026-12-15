using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Perfil;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Datos y ajustes de la cuenta del jugador.</summary>
[ApiController, Authorize]
[Route("api/mi-perfil")]
public class PerfilController(PerfilService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet]
    public Task<AjustesDto> Ajustes(CancellationToken ct) => svc.AjustesAsync(Uid, ct);

    [HttpPut]
    public async Task<IActionResult> Guardar(GuardarDatosRequest r, CancellationToken ct) { await svc.GuardarDatosAsync(Uid, r, ct); return NoContent(); }

    [HttpPut("preferencias")]
    public async Task<IActionResult> Preferencia(PreferenciaRequest r, CancellationToken ct) { await svc.EstablecerAsync(Uid, r, ct); return NoContent(); }
}
