using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Personas, equipos y usuarios de una organización (escuela, ayuntamiento o grupo de amigos).</summary>
[ApiController, Authorize]
[Route("api")]
public class EscuelaController(EscuelaService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("organizaciones/{org:guid}/jugadores")]
    public Task<List<JugadorDto>> Jugadores(Guid org, CancellationToken ct) => svc.JugadoresAsync(Uid, org, ct);

    [HttpPost("organizaciones/{org:guid}/jugadores")]
    public async Task<ActionResult<JugadorDto>> CrearJugador(Guid org, CrearJugadorRequest req, CancellationToken ct) =>
        await svc.CrearJugadorAsync(Uid, org, req, ct);

    [HttpGet("organizaciones/{org:guid}/equipos")]
    public Task<List<EquipoDto>> Equipos(Guid org, CancellationToken ct) => svc.EquiposAsync(Uid, org, ct);

    [HttpPost("organizaciones/{org:guid}/equipos")]
    public async Task<ActionResult<EquipoDto>> CrearEquipo(Guid org, CrearEquipoRequest req, CancellationToken ct) =>
        await svc.CrearEquipoAsync(Uid, org, req, ct);

    [HttpGet("organizaciones/{org:guid}/usuarios")]
    public Task<List<UsuarioOrgDto>> Usuarios(Guid org, CancellationToken ct) => svc.UsuariosAsync(Uid, org, ct);

    [HttpGet("organizaciones/{org:guid}/invitaciones/entrenador")]
    public Task<bool> TieneInvitacionEntrenador(Guid org, CancellationToken ct) => svc.TieneInvitacionEntrenadorAsync(Uid, org, ct);

    [HttpPost("organizaciones/{org:guid}/invitaciones")]
    public async Task<ActionResult<Guid>> Invitar(Guid org, InvitarRequest req, CancellationToken ct) =>
        await svc.InvitarAsync(Uid, org, req, ct);

    [HttpPut("equipos/{equipo:guid}/categoria")]
    public async Task<IActionResult> AsignarCategoria(Guid equipo, CategoriaEquipoRequest req, CancellationToken ct)
    {
        await svc.AsignarCategoriaAsync(Uid, equipo, req.Categoria, ct);
        return NoContent();
    }

    [HttpGet("equipos/{equipo:guid}/jugadores")]
    public Task<List<MiembroDto>> Plantilla(Guid equipo, CancellationToken ct) => svc.PlantillaAsync(Uid, equipo, ct);

    [HttpPost("equipos/{equipo:guid}/jugadores")]
    public async Task<IActionResult> AnadirJugador(Guid equipo, AnadirJugadorRequest req, CancellationToken ct)
    {
        await svc.AnadirJugadorAsync(Uid, equipo, req.JugadorId, ct);
        return NoContent();
    }

    [HttpPut("equipos/{equipo:guid}")]
    public async Task<ActionResult<EquipoDto>> ActualizarEquipo(Guid equipo, ActualizarEquipoRequest req, CancellationToken ct) =>
        await svc.ActualizarEquipoAsync(Uid, equipo, req, ct);

    [HttpDelete("equipos/{equipo:guid}")]
    public async Task<IActionResult> EliminarEquipo(Guid equipo, CancellationToken ct)
    {
        await svc.EliminarEquipoAsync(Uid, equipo, ct);
        return NoContent();
    }

    [HttpDelete("equipos/{equipo:guid}/jugadores/{jugador:guid}")]
    public async Task<IActionResult> QuitarJugador(Guid equipo, Guid jugador, CancellationToken ct)
    {
        await svc.QuitarJugadorAsync(Uid, equipo, jugador, ct);
        return NoContent();
    }

    [HttpGet("equipos/{equipo:guid}/entrenadores")]
    public Task<List<UsuarioOrgDto>> Entrenadores(Guid equipo, CancellationToken ct) => svc.EntrenadoresAsync(Uid, equipo, ct);

    [HttpDelete("equipos/{equipo:guid}/entrenadores/{usuario:guid}")]
    public async Task<IActionResult> QuitarEntrenador(Guid equipo, Guid usuario, CancellationToken ct)
    {
        await svc.QuitarEntrenadorAsync(Uid, equipo, usuario, ct);
        return NoContent();
    }

    [HttpPost("equipos/{equipo:guid}/entrenadores")]
    public async Task<IActionResult> AsignarEntrenador(Guid equipo, AsignarEntrenadorRequest req, CancellationToken ct)
    {
        await svc.AsignarEntrenadorAsync(Uid, equipo, req.UsuarioId, ct);
        return NoContent();
    }
}
