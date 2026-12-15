using System.Security.Claims;
using IberiaTechnology.LigariaFriends.Services.Application.Ligas;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Ligas de un grupo: participantes, calendario, partidos, resultados y clasificación.</summary>
[ApiController, Authorize]
[Route("api")]
public class LigasController(LigasService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("grupos/{grupo:guid}/ligas")]
    public Task<List<LigaDto>> Ligas(Guid grupo, CancellationToken ct) => svc.LigasAsync(Uid, grupo, ct);

    [HttpPost("grupos/{grupo:guid}/ligas")]
    public async Task<IActionResult> Crear(Guid grupo, CrearLigaRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearAsync(Uid, grupo, r, ct) });

    [HttpGet("ligas/{liga:guid}/participantes")]
    public Task<List<ParticipanteDto>> Participantes(Guid liga, CancellationToken ct) => svc.ParticipantesAsync(Uid, liga, ct);

    [HttpGet("ligas/{liga:guid}/jugadores-inscritos")]
    public Task<List<Guid>> Inscritos(Guid liga, CancellationToken ct) => svc.JugadoresInscritosAsync(Uid, liga, ct);

    [HttpPost("ligas/{liga:guid}/participantes")]
    public async Task<IActionResult> Agregar(Guid liga, AgregarParticipanteRequest r, CancellationToken ct) => Ok(new { id = await svc.AgregarParticipanteAsync(Uid, liga, r, ct) });

    [HttpDelete("participantes/{id:guid}")]
    public async Task<IActionResult> Quitar(Guid id, CancellationToken ct) { await svc.QuitarParticipanteAsync(Uid, id, ct); return NoContent(); }

    [HttpPost("ligas/{liga:guid}/calendario")]
    public async Task<CalendarioDto> Calendario(Guid liga, CancellationToken ct) => new(await svc.GenerarCalendarioAsync(Uid, liga, ct));

    [HttpGet("ligas/{liga:guid}/partidos")]
    public Task<List<PartidoLigaDto>> Partidos(Guid liga, CancellationToken ct) => svc.PartidosAsync(Uid, liga, ct);

    [HttpPost("ligas/{liga:guid}/partidos")]
    public async Task<IActionResult> CrearPartido(Guid liga, CrearPartidoRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearPartidoAsync(Uid, liga, r, ct) });

    [HttpGet("ligas/{liga:guid}/clasificacion")]
    public Task<List<FilaClasificacionDto>> Clasificacion(Guid liga, CancellationToken ct) => svc.ClasificacionAsync(Uid, liga, ct);

    [HttpPut("partidos/{id:guid}/resultado")]
    public async Task<IActionResult> Resultado(Guid id, RegistrarResultadoRequest r, CancellationToken ct) => Ok(new { ganador = await svc.RegistrarResultadoAsync(Uid, id, r, ct) });

    [HttpPut("partidos/{id:guid}/puntos")]
    public async Task<IActionResult> Puntos(Guid id, GuardarPuntosRequest r, CancellationToken ct) { await svc.GuardarPuntosAsync(Uid, id, r.Puntos, ct); return NoContent(); }
}
