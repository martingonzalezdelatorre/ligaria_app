using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.TextosLegales;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Textos legales de cada escuela u organización (Administración → Textos legales) y su aceptación por los tutores.</summary>
[ApiController, Authorize]
[Route("api")]
public class TextosLegalesController(TextosLegalesService textos) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    // ── Gestión ──
    [HttpGet("organizaciones/{org:guid}/textos-legales")]
    public Task<List<TextoLegalDto>> Listar(Guid org, CancellationToken ct) => textos.ListarAsync(Uid, org, ct);

    [HttpPost("organizaciones/{org:guid}/textos-legales")]
    public Task<TextoLegalDto> Crear(Guid org, GuardarTextoLegalRequest req, CancellationToken ct) => textos.CrearAsync(Uid, org, req, ct);

    [HttpPut("textos-legales/{id:guid}")]
    public Task<TextoLegalDto> Actualizar(Guid id, GuardarTextoLegalRequest req, CancellationToken ct) => textos.ActualizarAsync(Uid, id, req, ct);

    [HttpPut("textos-legales/{id:guid}/activo")]
    public async Task<IActionResult> Activar(Guid id, [FromBody] ActivoRequest req, CancellationToken ct) { await textos.CambiarActivoAsync(Uid, id, req.Activo, ct); return NoContent(); }

    [HttpDelete("textos-legales/{id:guid}")]
    public async Task<IActionResult> Eliminar(Guid id, CancellationToken ct) { await textos.EliminarAsync(Uid, id, ct); return NoContent(); }

    [HttpGet("textos-legales/{id:guid}/versiones")]
    public Task<List<TextoLegalVersionDto>> Versiones(Guid id, CancellationToken ct) => textos.VersionesAsync(Uid, id, ct);

    // ── Tutores ──
    [HttpGet("organizaciones/{org:guid}/textos-legales/vigentes")]
    public Task<List<TextoLegalDto>> Vigentes(Guid org, [FromQuery] string? proceso, CancellationToken ct) => textos.VigentesAsync(Uid, org, proceso, ct);

    [HttpGet("textos-legales/pendientes")]
    public Task<List<TextoLegalPendienteDto>> Pendientes([FromQuery] Guid? jugador, [FromQuery] string? proceso, CancellationToken ct) => textos.PendientesAsync(Uid, jugador, proceso, ct);

    [HttpPut("jugadores/{jugador:guid}/textos-legales/{texto:guid}")]
    public async Task<IActionResult> Aceptar(Guid jugador, Guid texto, [FromBody] AceptarTextoRequest req, CancellationToken ct) { await textos.AceptarAsync(Uid, jugador, texto, req.Version, ct); return NoContent(); }
}

public sealed record ActivoRequest(bool Activo);
public sealed record AceptarTextoRequest(int Version);
