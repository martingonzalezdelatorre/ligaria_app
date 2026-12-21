using System.Security.Claims;
using System.Text.Json;
using IberiaTechnology.LigariaFriends.Services.Application.Amistosos;
using IberiaTechnology.LigariaFriends.Services.Application.Ligas;
using IberiaTechnology.LigariaFriends.Services.Application.Ranking;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Controllers;

/// <summary>Amistosos, confirmación y borrado autorizado de resultados.</summary>
[ApiController, Authorize]
[Route("api")]
public class AmistososController(AmistososService svc, ConfirmacionesService conf) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    /// <summary>Amistosos de un grupo; sin <c>grupoId</c>, los amistosos entre amigos sin grupo.</summary>
    [HttpGet("amistosos")]
    public Task<List<AmistosoDto>> Listar([FromQuery] Guid? grupoId, CancellationToken ct) => svc.ListarAsync(Uid, grupoId, ct);

    [HttpPost("amistosos")]
    public async Task<IActionResult> Crear(CrearAmistosoRequest r, CancellationToken ct) => Ok(new { id = await svc.CrearAsync(Uid, r, ct) });

    [HttpDelete("amistosos/{id:guid}")]
    public async Task<IActionResult> Eliminar(Guid id, CancellationToken ct) { await svc.EliminarAsync(Uid, id, ct); return NoContent(); }

    [HttpPut("amistosos/{id:guid}/resultado")]
    public async Task<IActionResult> Resultado(Guid id, RegistrarResultadoRequest r, CancellationToken ct) => Ok(new { ganador = await svc.RegistrarResultadoAsync(Uid, id, r, ct) });

    [HttpPut("amistosos/{id:guid}/puntos")]
    public async Task<IActionResult> Puntos(Guid id, GuardarPuntosRequest r, CancellationToken ct) { await svc.GuardarPuntosAsync(Uid, id, r.Puntos, ct); return NoContent(); }

    [HttpGet("confirmaciones")]
    public Task<List<ConfirmacionDto>> Confirmaciones([FromQuery] Guid? grupoId, CancellationToken ct) => conf.DelGrupoAsync(Uid, grupoId, ct);

    [HttpPost("confirmaciones")]
    public async Task<IActionResult> Confirmar(PartidoRefRequest r, CancellationToken ct) { await conf.ConfirmarAsync(Uid, r.AmistosoId, r.PartidoId, ct); return NoContent(); }

    [HttpPost("borrados/autorizar")]
    public async Task<BorradoDto> Autorizar(PartidoRefRequest r, CancellationToken ct) => new(await conf.AutorizarBorradoAsync(Uid, r.AmistosoId, r.PartidoId, ct));

    [HttpPost("borrados/retirar")]
    public async Task<IActionResult> Retirar(PartidoRefRequest r, CancellationToken ct) { await conf.RetirarAutorizacionAsync(Uid, r.AmistosoId, r.PartidoId, ct); return NoContent(); }
}

/// <summary>Marcador en directo de un partido.</summary>
[ApiController, Authorize]
[Route("api/marcador")]
public class MarcadorController(MarcadorService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    /// <summary>Publica el tanteo; con <c>estado</c> nulo retira el marcador.</summary>
    [HttpPut]
    public async Task<IActionResult> Publicar(PublicarMarcadorRequest r, CancellationToken ct) { await svc.PublicarAsync(Uid, r.AmistosoId, r.PartidoId, r.Estado, ct); return NoContent(); }

    /// <summary>Tanteo actual (JSON); 204 si no se está puntuando.</summary>
    [HttpGet]
    public async Task<IActionResult> Ver([FromQuery] Guid? amistosoId, [FromQuery] Guid? partidoId, CancellationToken ct) =>
        await svc.VerAsync(Uid, amistosoId, partidoId, ct) is { } json ? Content(json, "application/json") : NoContent();

    [HttpGet("en-directo")]
    public Task<List<Guid>> EnDirecto([FromQuery] Guid? grupoId, CancellationToken ct) => svc.EnDirectoAsync(Uid, grupoId, ct);
}

/// <summary>Rankings y estadísticas.</summary>
[ApiController, Authorize]
[Route("api")]
public class RankingController(RankingService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    [HttpGet("ranking/global")] public Task<List<PuestoDto>> Global([FromQuery] int limite = 100, [FromQuery] string? deporte = null, CancellationToken ct = default) => svc.GlobalAsync(Uid, limite, ct, deporte);
    [HttpGet("ranking/provincia")] public Task<List<PuestoDto>> Provincia([FromQuery] int limite = 100, [FromQuery] string? deporte = null, CancellationToken ct = default) => svc.ProvinciaAsync(Uid, limite, ct, deporte);
    [HttpGet("ranking/localidad")] public Task<List<PuestoDto>> Localidad([FromQuery] int limite = 100, [FromQuery] string? deporte = null, CancellationToken ct = default) => svc.LocalidadAsync(Uid, limite, ct, deporte);
    [HttpGet("ranking/grupo/{grupo:guid}")] public Task<List<PuestoDto>> Grupo(Guid grupo, [FromQuery] string? deporte, CancellationToken ct) => svc.GrupoAsync(Uid, grupo, ct, deporte);
    [HttpGet("estadisticas/mias")] public Task<EstadisticasDto> Mias([FromQuery] string? deporte, CancellationToken ct) => svc.MiasAsync(Uid, ct, deporte);
    [HttpGet("estadisticas/grupo/{grupo:guid}")] public Task<List<EstadisticasDto>> EstadisticasGrupo(Guid grupo, [FromQuery] string? deporte, CancellationToken ct) => svc.GrupoEstadisticasAsync(Uid, grupo, ct, deporte);
}
