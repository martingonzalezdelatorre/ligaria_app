using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Social;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Búsqueda de jugadores, amigos, WhatsApp y mensajes internos.</summary>
[ApiController, Authorize]
[Route("api")]
public class SocialController(SocialService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("jugadores")]
    public Task<List<JugadorBuscadoDto>> Buscar([FromQuery] string? texto, [FromQuery] string? provincia, [FromQuery] string? localidad, [FromQuery] int limite = 50, CancellationToken ct = default) =>
        svc.BuscarAsync(Uid, texto, provincia, localidad, limite, ct);

    [HttpPost("amigos/{usuario:guid}")]
    public async Task<IActionResult> AnadirAmigo(Guid usuario, CancellationToken ct) { await svc.AnadirAmigoAsync(Uid, usuario, ct); return NoContent(); }

    /// <summary>Teléfono para WhatsApp; 204 si la persona no lo comparte.</summary>
    [HttpGet("jugadores/{usuario:guid}/whatsapp")]
    public async Task<IActionResult> Whatsapp(Guid usuario, CancellationToken ct) => await svc.WhatsappAsync(Uid, usuario, ct) is { } t ? Ok(new { telefono = t }) : NoContent();

    [HttpGet("conversaciones")]
    public Task<List<ConversacionDto>> Conversaciones(CancellationToken ct) => svc.ConversacionesAsync(Uid, ct);

    [HttpGet("conversaciones/{con:guid}/mensajes")]
    public Task<List<MensajeDto>> Mensajes(Guid con, CancellationToken ct) => svc.MensajesAsync(Uid, con, ct);

    [HttpPost("conversaciones/{con:guid}/mensajes")]
    public async Task<IActionResult> Enviar(Guid con, EnviarMensajeRequest r, CancellationToken ct) { await svc.EnviarAsync(Uid, con, r.Texto, ct); return NoContent(); }

    [HttpPut("conversaciones/{con:guid}/leidos")]
    public async Task<IActionResult> Leidos(Guid con, CancellationToken ct) { await svc.MarcarLeidosAsync(Uid, con, ct); return NoContent(); }
}
