using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Entrenos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Entrenos de los equipos y convocatorias a partidos.</summary>
[ApiController, Authorize]
[Route("api")]
public class EntrenosController(EntrenosService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("entrenos")]
    public Task<List<EntrenoDto>> Entrenos(CancellationToken ct) => svc.MisEntrenosAsync(Uid, ct);

    [HttpPost("entrenos")]
    public async Task<ActionResult<Guid>> Crear(EntrenoRequest req, CancellationToken ct) => await svc.CrearEntrenoAsync(Uid, req, ct);

    [HttpPut("entrenos/{id:guid}")]
    public async Task<IActionResult> Actualizar(Guid id, EntrenoRequest req, CancellationToken ct) { await svc.ActualizarEntrenoAsync(Uid, id, req, ct); return NoContent(); }

    [HttpDelete("entrenos/{id:guid}")]
    public async Task<IActionResult> Eliminar(Guid id, CancellationToken ct) { await svc.EliminarEntrenoAsync(Uid, id, ct); return NoContent(); }

    /// <summary>Convocatorias de un partido, o (sin <c>encuentro</c>) aquellas a las que puedo responder.</summary>
    [HttpGet("convocatorias")]
    public Task<List<ConvocatoriaDto>> Convocatorias([FromQuery] Guid? encuentro, CancellationToken ct) => svc.ConvocatoriasAsync(Uid, encuentro, ct);

    [HttpPut("encuentros/{id:guid}/convocatoria/respuesta")]
    public async Task<IActionResult> Responder(Guid id, ResponderConvocatoriaRequest req, CancellationToken ct) { await svc.ResponderAsync(Uid, id, req, ct); return NoContent(); }

    [HttpPut("encuentros/{id:guid}/convocatoria")]
    public async Task<IActionResult> Convocar(Guid id, ConvocarRequest req, CancellationToken ct) { await svc.ConvocarAsync(Uid, id, req, ct); return NoContent(); }
}
