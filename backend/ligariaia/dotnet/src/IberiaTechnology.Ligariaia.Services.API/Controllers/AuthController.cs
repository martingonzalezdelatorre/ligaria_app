using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Auth;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

[ApiController]
[Route("api/auth")]
public class AuthController(AuthService auth) : ControllerBase
{
    [HttpPost("login"), AllowAnonymous]
    public async Task<ActionResult<TokenResponse>> Login(LoginRequest req, CancellationToken ct) =>
        await auth.LoginAsync(req, ct);

    [HttpPost("registro"), AllowAnonymous, Microsoft.AspNetCore.RateLimiting.EnableRateLimiting("publico")]
    public async Task<ActionResult<TokenResponse>> Registro(RegistroRequest req, CancellationToken ct) =>
        await auth.RegistrarAsync(req, ct);

    /// <summary>Siempre 204: no revela si el correo existe.</summary>
    [HttpPost("solicitar-reset"), AllowAnonymous, Microsoft.AspNetCore.RateLimiting.EnableRateLimiting("publico")]
    public async Task<IActionResult> SolicitarReset(SolicitarResetRequest req, CancellationToken ct)
    {
        await auth.SolicitarResetAsync(req, ct);
        return NoContent();
    }

    [HttpPost("restablecer-password"), AllowAnonymous]
    public async Task<IActionResult> RestablecerPassword(RestablecerPasswordRequest req, CancellationToken ct)
    {
        await auth.RestablecerPasswordAsync(req, ct);
        return NoContent();
    }

    [HttpGet("me"), Authorize]
    public async Task<ActionResult<PerfilResponse>> Me(CancellationToken ct) =>
        await auth.PerfilAsync(UsuarioId, ct);

    [HttpPost("cambiar-password"), Authorize]
    public async Task<IActionResult> CambiarPassword(CambiarPasswordRequest req, CancellationToken ct)
    {
        await auth.CambiarPasswordAsync(UsuarioId, req, ct);
        return NoContent();
    }

    private Guid UsuarioId => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);
}
