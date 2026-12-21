using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Auth;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

[ApiController]
[Route("api/auth")]
public class AuthController(AuthService auth) : ControllerBase
{
    [HttpPost("login"), AllowAnonymous]
    public async Task<ActionResult<TokenResponse>> Login(LoginRequest req, CancellationToken ct) =>
        await auth.LoginAsync(req, ct);

    [HttpPost("registro"), AllowAnonymous]
    public async Task<IActionResult> Registro(RegistroRequest req, CancellationToken ct)
    {
        await auth.RegistrarAsync(req, ct);
        return Accepted();
    }

    /// <summary>Destino del enlace del correo. Solo muestra un botón: los filtros de correo que abren enlaces no confirman nada.</summary>
    [HttpGet("verificar-correo"), AllowAnonymous]
    public ContentResult PaginaVerificacion() => Pagina("Confirma tu cuenta",
        "<form method=\"post\"><button type=\"submit\">Confirmar mi correo</button></form>");

    [HttpPost("verificar-correo"), AllowAnonymous]
    public async Task<ContentResult> VerificarCorreo([FromQuery] string? email, [FromQuery] string? token, CancellationToken ct)
    {
        try
        {
            await auth.VerificarCorreoAsync(email, token, ct);
            return Pagina("Cuenta confirmada", "<p>Ya puedes iniciar sesión en Ligaria Friends.</p>");
        }
        catch (AuthException e)
        {
            return Pagina("No se pudo confirmar", $"<p>{e.Message}</p>", e.Status);
        }
    }

    private ContentResult Pagina(string titulo, string cuerpo, int status = 200) => new()
    {
        StatusCode = status,
        ContentType = "text/html; charset=utf-8",
        Content = $"<!doctype html><html lang=\"es\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><meta name=\"referrer\" content=\"no-referrer\"><title>{titulo} · Ligaria Friends</title><style>body{{font-family:system-ui,sans-serif;max-width:26rem;margin:4rem auto;padding:0 1rem;text-align:center}}button{{font:inherit;padding:.8rem 1.4rem;border:0;border-radius:.8rem;background:#d4ff5f;cursor:pointer}}</style></head><body><h1>{titulo}</h1>{cuerpo}</body></html>",
    };

    /// <summary>Siempre 204: no revela si el correo existe.</summary>
    [HttpPost("solicitar-reset"), AllowAnonymous]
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
