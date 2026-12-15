using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Familia;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Fichas, equipos de la familia, tutores y alta de hijos.</summary>
[ApiController, Authorize]
[Route("api")]
public class FamiliaController(FamiliaService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("mis-equipos")]
    public Task<List<MiEquipoDto>> MisEquipos(CancellationToken ct) => svc.MisEquiposAsync(Uid, ct);

    [HttpGet("mis-fichas")]
    public Task<List<FichaDto>> MisFichas(CancellationToken ct) => svc.MisFichasAsync(Uid, ct);

    [HttpGet("mis-jugadores-equipo")]
    public Task<List<JugadorMioDto>> MisJugadores(CancellationToken ct) => svc.MisJugadoresPorEquipoAsync(Uid, ct);

    // ── Tutores (administración de la escuela) ──
    [HttpPost("tutores/consulta")]
    public Task<List<TutorDto>> Tutores(ConsultaTutoresRequest req, CancellationToken ct) => svc.TutoresDeAsync(Uid, req.Jugadores ?? [], ct);

    [HttpPost("organizaciones/{org:guid}/jugadores-con-tutores")]
    public async Task<ActionResult<Guid>> CrearConTutores(Guid org, CrearJugadorConTutoresRequest req, CancellationToken ct) => await svc.CrearJugadorConTutoresAsync(Uid, org, req, ct);

    [HttpPost("jugadores/{id:guid}/tutores")]
    public async Task<ActionResult<string>> AnadirTutor(Guid id, TutorNuevoRequest req, CancellationToken ct) => await svc.AnadirTutorAsync(Uid, id, req, ct);

    [HttpPut("jugadores/{id:guid}/tutores")]
    public async Task<ActionResult<string>> EditarTutor(Guid id, EditarTutorPendienteRequest req, CancellationToken ct) => await svc.EditarTutorPendienteAsync(Uid, id, req, ct);

    [HttpPost("organizaciones/{org:guid}/invitaciones-familia")]
    public Task<InvitacionesFamiliaResultado> Invitar(Guid org, InvitacionesFamiliaRequest req, CancellationToken ct) => svc.EnviarInvitacionesAsync(Uid, org, req.Emails ?? [], ct);

    // ── Hijos (el tutor) ──
    [HttpPost("organizaciones/{org:guid}/hijos")]
    public async Task<ActionResult<Guid>> AnadirHijo(Guid org, HijoRequest req, CancellationToken ct) => await svc.AnadirHijoAsync(Uid, org, req, ct);

    [HttpPut("hijos/{id:guid}")]
    public async Task<IActionResult> EditarHijo(Guid id, HijoRequest req, CancellationToken ct) { await svc.EditarHijoAsync(Uid, id, req, ct); return NoContent(); }

    [HttpDelete("hijos/{id:guid}")]
    public async Task<IActionResult> BorrarHijo(Guid id, CancellationToken ct) { await svc.BorrarHijoAsync(Uid, id, ct); return NoContent(); }
}
