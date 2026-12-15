using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Grupos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Grupos de amigos, sus miembros y los amigos del usuario.</summary>
[ApiController, Authorize]
[Route("api")]
public class GruposController(GruposService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("grupos")]
    public Task<List<GrupoDto>> Mis(CancellationToken ct) => svc.MisGruposAsync(Uid, ct);

    [HttpPost("grupos")]
    public async Task<IActionResult> Crear(CrearGrupoRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearAsync(Uid, r, ct) });

    [HttpPost("grupos/unirse")]
    public async Task<IActionResult> Unirse(UnirseRequest r, CancellationToken ct) => Ok(new { id = await svc.UnirseAsync(Uid, r, ct) });

    [HttpDelete("grupos/{id:guid}")]
    public async Task<IActionResult> Eliminar(Guid id, CancellationToken ct) { await svc.EliminarAsync(Uid, id, ct); return NoContent(); }

    [HttpPost("grupos/{id:guid}/codigo")]
    public async Task<CodigoDto> Regenerar(Guid id, CancellationToken ct) => new(await svc.RegenerarCodigoAsync(Uid, id, ct));

    [HttpDelete("grupos/{id:guid}/miembros/yo")]
    public async Task<IActionResult> Salir(Guid id, CancellationToken ct) { await svc.SalirAsync(Uid, id, ct); return NoContent(); }

    [HttpGet("grupos/{id:guid}/miembros")]
    public Task<List<MiembroDto>> Miembros(Guid id, CancellationToken ct) => svc.MiembrosAsync(Uid, id, ct);

    [HttpPut("grupos/{id:guid}/miembros/{usuario:guid}/admin")]
    public async Task<IActionResult> CambiarAdmin(Guid id, Guid usuario, CambiarAdminRequest r, CancellationToken ct) { await svc.CambiarAdminAsync(Uid, id, usuario, r.Admin, ct); return NoContent(); }

    [HttpDelete("grupos/{id:guid}/miembros/{usuario:guid}")]
    public async Task<IActionResult> Expulsar(Guid id, Guid usuario, CancellationToken ct) { await svc.ExpulsarAsync(Uid, id, usuario, ct); return NoContent(); }

    [HttpPost("grupos/{id:guid}/miembros")]
    public async Task<IActionResult> AnadirContacto(Guid id, AnadirContactoRequest r, CancellationToken ct) { await svc.AnadirContactoAGrupoAsync(Uid, id, r.UsuarioId, ct); return NoContent(); }

    [HttpPost("grupos/{id:guid}/invitaciones")]
    public async Task<IActionResult> Invitar(Guid id, InvitarEmailRequest r, CancellationToken ct) { await svc.InvitarPorEmailAsync(Uid, id, r, ct); return NoContent(); }

    [HttpGet("contactos")]
    public Task<List<ContactoDto>> Contactos(CancellationToken ct) => svc.ContactosAsync(Uid, ct);

    [HttpGet("jugadores-posibles")]
    public Task<List<JugadorPosibleDto>> Posibles(CancellationToken ct) => svc.JugadoresPosiblesAsync(Uid, ct);
}
