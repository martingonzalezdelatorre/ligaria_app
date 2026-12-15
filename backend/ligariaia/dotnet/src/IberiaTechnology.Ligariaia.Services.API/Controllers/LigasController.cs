using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Ligas;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Controllers;

/// <summary>Ligas: configuración, categorías, inscripciones, invitaciones y organizadores.</summary>
[ApiController, Authorize]
[Route("api")]
public class LigasController(LigasService svc) : ControllerBase
{
    private Guid Uid => Guid.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) ?? User.FindFirstValue("sub")!);

    // ── Ligas ──
    [HttpGet("ligas")]
    public Task<List<LigaDto>> Ligas([FromQuery] Guid? organizacion, CancellationToken ct) => svc.MisLigasAsync(Uid, organizacion, ct);

    [HttpGet("ligas/abiertas")]
    public Task<List<LigaAbiertaDto>> Abiertas(CancellationToken ct) => svc.LigasAbiertasAsync(Uid, ct);

    [HttpPost("organizaciones/{org:guid}/ligas")]
    public async Task<ActionResult<Guid>> Crear(Guid org, CrearLigaRequest req, CancellationToken ct) => await svc.CrearLigaAsync(Uid, org, req, ct);

    [HttpPut("ligas/{id:guid}")]
    public async Task<IActionResult> Editar(Guid id, EditarLigaRequest req, CancellationToken ct) { await svc.EditarAsync(Uid, id, req, ct); return NoContent(); }

    [HttpPost("ligas/{id:guid}/publicar")]
    public async Task<IActionResult> Publicar(Guid id, CancellationToken ct) { await svc.PublicarAsync(Uid, id, ct); return NoContent(); }

    [HttpPut("ligas/{id:guid}/categoria-equipo")]
    public async Task<IActionResult> CategoriaEquipo(Guid id, CategoriaEquipoLigaRequest req, CancellationToken ct) { await svc.ConfigurarCategoriaAsync(Uid, id, req.Categoria, ct); return NoContent(); }

    [HttpPut("ligas/{id:guid}/marcador")]
    public async Task<IActionResult> Marcador(Guid id, MarcadorRequest req, CancellationToken ct) { await svc.ConfigurarMarcadorAsync(Uid, id, req, ct); return NoContent(); }

    [HttpPut("ligas/{id:guid}/puntuacion")]
    public async Task<IActionResult> Puntuacion(Guid id, PuntuacionRequest req, CancellationToken ct) { await svc.ConfigurarPuntuacionAsync(Uid, id, req, ct); return NoContent(); }

    [HttpPut("ligas/{id:guid}/desempate")]
    public async Task<IActionResult> Desempate(Guid id, DesempateRequest req, CancellationToken ct) { await svc.FijarDesempateAsync(Uid, id, req.Criterios, ct); return NoContent(); }

    // ── Categorías de la liga ──
    [HttpGet("ligas/{id:guid}/categorias")]
    public Task<List<CategoriaLigaDto>> Categorias(Guid id, CancellationToken ct) => svc.CategoriasAsync(Uid, id, ct);

    [HttpPost("ligas/{id:guid}/categorias")]
    public async Task<ActionResult<Guid>> CrearCategoria(Guid id, CrearCategoriaRequest req, CancellationToken ct) => await svc.CrearCategoriaAsync(Uid, id, req, ct);

    [HttpDelete("categorias/{id:guid}")]
    public async Task<IActionResult> EliminarCategoria(Guid id, CancellationToken ct) { await svc.EliminarCategoriaAsync(Uid, id, ct); return NoContent(); }

    // ── Inscripciones ──
    [HttpPost("ligas/{id:guid}/inscripciones")]
    public async Task<ActionResult<string>> Inscribir(Guid id, InscribirRequest req, CancellationToken ct) => await svc.InscribirAsync(Uid, id, req, ct);

    [HttpGet("ligas/{id:guid}/inscripciones")]
    public Task<List<InscripcionDto>> Inscripciones(Guid id, CancellationToken ct) => svc.InscripcionesLigaAsync(Uid, id, ct);

    [HttpPost("inscripciones/{id:guid}/resolver")]
    public async Task<IActionResult> Resolver(Guid id, ResolverRequest req, CancellationToken ct) { await svc.ResolverInscripcionAsync(Uid, id, req.Aceptar, ct); return NoContent(); }

    [HttpGet("organizaciones/{org:guid}/inscripciones")]
    public Task<List<InscripcionDto>> InscripcionesEscuela(Guid org, CancellationToken ct) => svc.InscripcionesEscuelaAsync(Uid, org, ct);

    [HttpGet("organizaciones/{org:guid}/inscripciones/existen")]
    public Task<bool> TieneInscripciones(Guid org, CancellationToken ct) => svc.TieneInscripcionesAsync(Uid, org, ct);

    // ── Invitaciones de escuelas ──
    [HttpGet("escuelas-invitables")]
    public Task<List<EscuelaInvitableDto>> EscuelasInvitables(CancellationToken ct) => svc.EscuelasInvitablesAsync(Uid, ct);

    [HttpGet("ligas/{id:guid}/invitaciones")]
    public Task<List<InvitacionLigaDto>> InvitacionesLiga(Guid id, CancellationToken ct) => svc.InvitacionesLigaAsync(Uid, id, ct);

    [HttpPost("ligas/{id:guid}/invitaciones")]
    public async Task<IActionResult> InvitarEscuela(Guid id, InvitarEscuelaRequest req, CancellationToken ct) { await svc.InvitarEscuelaAsync(Uid, id, req.OrganizacionId, ct); return NoContent(); }

    [HttpDelete("ligas/{id:guid}/invitaciones/{org:guid}")]
    public async Task<IActionResult> RetirarInvitacion(Guid id, Guid org, CancellationToken ct) { await svc.RetirarInvitacionAsync(Uid, id, org, ct); return NoContent(); }

    [HttpGet("invitaciones-liga")]
    public Task<List<MiInvitacionDto>> MisInvitaciones(CancellationToken ct) => svc.MisInvitacionesAsync(Uid, ct);

    [HttpPost("ligas/{id:guid}/invitaciones/{org:guid}/responder")]
    public async Task<IActionResult> Responder(Guid id, Guid org, ResponderInvitacionRequest req, CancellationToken ct) { await svc.ResponderInvitacionAsync(Uid, id, org, req.Aceptar, ct); return NoContent(); }

    // ── Organizadores ──
    [HttpGet("organizaciones/{org:guid}/organizadores")]
    public Task<List<UsuarioOrganizadorDto>> OrganizadoresOrg(Guid org, CancellationToken ct) => svc.OrganizadoresOrgAsync(Uid, org, ct);

    [HttpGet("ligas/{id:guid}/organizadores")]
    public Task<List<OrganizadorLigaDto>> Organizadores(Guid id, CancellationToken ct) => svc.OrganizadoresAsync(Uid, id, ct);

    [HttpPost("ligas/{id:guid}/organizadores")]
    public async Task<ActionResult<string>> AsignarOrganizador(Guid id, EmailRequest req, CancellationToken ct) => await svc.AsignarOrganizadorAsync(Uid, id, req.Email, ct);

    [HttpDelete("ligas/{id:guid}/organizadores/invitacion")]
    public async Task<IActionResult> RetirarInvitacionOrganizador(Guid id, [FromQuery] string email, CancellationToken ct) { await svc.RetirarInvitacionOrganizadorAsync(Uid, id, email, ct); return NoContent(); }

    [HttpDelete("ligas/{id:guid}/organizadores/{usuario:guid}")]
    public async Task<IActionResult> QuitarOrganizador(Guid id, Guid usuario, CancellationToken ct) { await svc.QuitarOrganizadorAsync(Uid, id, usuario, ct); return NoContent(); }
}
