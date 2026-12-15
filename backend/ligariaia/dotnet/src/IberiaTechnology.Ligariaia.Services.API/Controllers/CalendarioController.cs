using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Calendario;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Calendario, encuentros, resultados y clasificación de una liga.</summary>
[ApiController, Authorize]
[Route("api")]
public class CalendarioController(CalendarioService calendario, EncuentrosService enc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    // ── Generación ──
    [HttpPost("ligas/{id:guid}/calendario")]
    public async Task<ActionResult<int>> Calendario(Guid id, GenerarCalendarioRequest req, CancellationToken ct) => await calendario.GenerarCalendarioAsync(Uid, id, req, ct);

    [HttpPost("ligas/{id:guid}/eliminatoria")]
    public async Task<ActionResult<int>> Eliminatoria(Guid id, GenerarEliminatoriaRequest req, CancellationToken ct) => await calendario.GenerarEliminatoriaAsync(Uid, id, req, ct);

    [HttpPost("ligas/{id:guid}/playoff")]
    public async Task<ActionResult<int>> Playoff(Guid id, GenerarPlayoffRequest req, CancellationToken ct) => await calendario.GenerarPlayoffAsync(Uid, id, req, ct);

    // ── Consulta ──
    [HttpGet("ligas/{id:guid}/encuentros")]
    public Task<List<EncuentroDto>> Encuentros(Guid id, CancellationToken ct) => enc.EncuentrosAsync(Uid, id, ct);

    [HttpGet("ligas/{id:guid}/descansos")]
    public Task<List<DescansoDto>> Descansos(Guid id, CancellationToken ct) => enc.DescansosAsync(Uid, id, ct);

    [HttpGet("ligas/{id:guid}/pasan-directo")]
    public Task<List<DescansoDto>> PasanDirecto(Guid id, CancellationToken ct) => enc.PasanDirectoAsync(Uid, id, ct);

    [HttpGet("ligas/{id:guid}/clasificacion")]
    public Task<List<FilaClasificacionDto>> Clasificacion(Guid id, CancellationToken ct) => enc.ClasificacionAsync(Uid, id, ct);

    [HttpGet("encuentros/{id:guid}")]
    public Task<DetalleEncuentroDto> Detalle(Guid id, CancellationToken ct) => enc.DetalleAsync(Uid, id, ct);

    // ── Programación, resultados y cierre ──
    [HttpPut("encuentros/{id:guid}/programacion")]
    public async Task<IActionResult> Programar(Guid id, ProgramarRequest req, CancellationToken ct) { await enc.ProgramarAsync(Uid, id, req, ct); return NoContent(); }

    [HttpPut("encuentros/{id:guid}/estado")]
    public async Task<IActionResult> Estado(Guid id, EstadoEncuentroRequest req, CancellationToken ct) { await enc.CambiarEstadoAsync(Uid, id, req.Estado, ct); return NoContent(); }

    [HttpPut("encuentros/{id:guid}/resultado")]
    public async Task<IActionResult> Resultado(Guid id, ResultadoRequest req, CancellationToken ct) { await enc.RegistrarResultadoAsync(Uid, id, req, ct); return NoContent(); }

    [HttpPost("ligas/{id:guid}/finalizar")]
    public async Task<IActionResult> Finalizar(Guid id, CancellationToken ct) { await enc.FinalizarAsync(Uid, id, ct); return NoContent(); }

    [HttpPost("ligas/{id:guid}/reabrir")]
    public async Task<IActionResult> Reabrir(Guid id, CancellationToken ct) { await enc.ReabrirAsync(Uid, id, ct); return NoContent(); }
}
