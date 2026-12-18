using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.TextosLegales;

public sealed record TextoLegalDto(Guid Id, Guid OrganizacionId, string Titulo, string Contenido, string Proceso, bool Activo, bool Obligatorio,
    int Version, DateTimeOffset CreadoEn, DateTimeOffset ActualizadoEn, int Aceptaciones);

public sealed record TextoLegalVersionDto(int Version, string Titulo, string Contenido, DateTimeOffset CreadoEn);

public sealed record GuardarTextoLegalRequest(string Titulo, string Contenido, string Proceso, bool Activo = true, bool Obligatorio = true);

/// <summary>Texto que un tutor tiene que aceptar (por primera vez o porque la escuela publicó una versión nueva) para un jugador.</summary>
public sealed record TextoLegalPendienteDto(Guid JugadorId, string JugadorNombre, Guid TextoLegalId, string Titulo, string Contenido,
    string Proceso, bool Obligatorio, int Version, bool EsNuevaVersion);

/// <summary>Textos legales de cada escuela u organización: alta, edición con versionado, activación y aceptación por los tutores.</summary>
public sealed class TextosLegalesService(IAppDbContext db, Acceso acceso, TimeProvider clock)
{
    // ───────── Gestión (administrador de escuela / organizador de liga) ─────────
    public async Task<List<TextoLegalDto>> ListarAsync(Guid uid, Guid org, CancellationToken ct)
    {
        await acceso.ExigirGestionaAsync(uid, org, ct);
        var textos = await db.TextosLegales.AsNoTracking().Where(t => t.OrganizacionId == org)
            .OrderBy(t => t.Proceso).ThenBy(t => t.Titulo).ToListAsync(ct);
        var ids = textos.Select(t => t.Id).ToList();
        var aceptadas = await db.AceptacionesTextoLegal.AsNoTracking().Where(a => ids.Contains(a.TextoLegalId))
            .GroupBy(a => a.TextoLegalId).Select(g => new { Id = g.Key, N = g.Count() }).ToDictionaryAsync(x => x.Id, x => x.N, ct);
        return textos.Select(t => Dto(t, aceptadas.GetValueOrDefault(t.Id))).ToList();
    }

    public async Task<TextoLegalDto> CrearAsync(Guid uid, Guid org, GuardarTextoLegalRequest r, CancellationToken ct)
    {
        await acceso.ExigirGestionaAsync(uid, org, ct);
        if (!await db.Organizaciones.AnyAsync(o => o.Id == org, ct)) throw NegocioException.NoEncontrado("Organización no encontrada.");
        var (titulo, contenido) = Validar(r);
        var ahora = clock.GetUtcNow();
        var t = new TextoLegal
        {
            Id = Guid.NewGuid(), OrganizacionId = org, Titulo = titulo, Contenido = contenido, Proceso = r.Proceso,
            Activo = r.Activo, Obligatorio = r.Obligatorio, Version = 1, CreadoEn = ahora, ActualizadoEn = ahora,
        };
        t.Versiones.Add(new TextoLegalVersion { Version = 1, Titulo = titulo, Contenido = contenido, CreadoPor = uid, CreadoEn = ahora });
        db.TextosLegales.Add(t);
        await db.SaveChangesAsync(ct);
        return Dto(t, 0);
    }

    /// <summary>Edita el texto. Si cambia el título o el contenido se crea una versión nueva que los tutores verán como pendiente.</summary>
    public async Task<TextoLegalDto> ActualizarAsync(Guid uid, Guid id, GuardarTextoLegalRequest r, CancellationToken ct)
    {
        var t = await CargarGestionadoAsync(uid, id, ct);
        var (titulo, contenido) = Validar(r);
        var ahora = clock.GetUtcNow();
        if (t.Titulo != titulo || t.Contenido != contenido)
        {
            t.Version++;
            t.Titulo = titulo; t.Contenido = contenido;
            db.TextosLegalesVersiones.Add(new TextoLegalVersion { TextoLegalId = t.Id, Version = t.Version, Titulo = titulo, Contenido = contenido, CreadoPor = uid, CreadoEn = ahora });
        }
        t.Proceso = r.Proceso; t.Activo = r.Activo; t.Obligatorio = r.Obligatorio; t.ActualizadoEn = ahora;
        await db.SaveChangesAsync(ct);
        return Dto(t, await db.AceptacionesTextoLegal.CountAsync(a => a.TextoLegalId == id, ct));
    }

    public async Task CambiarActivoAsync(Guid uid, Guid id, bool activo, CancellationToken ct)
    {
        var t = await CargarGestionadoAsync(uid, id, ct);
        t.Activo = activo; t.ActualizadoEn = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Solo se borra un texto que nadie ha aceptado; si ya hay firmas se desactiva para conservar la prueba.</summary>
    public async Task EliminarAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var t = await CargarGestionadoAsync(uid, id, ct);
        if (await db.AceptacionesTextoLegal.AnyAsync(a => a.TextoLegalId == id, ct))
            throw NegocioException.Conflicto("TEXTO_CON_ACEPTACIONES", "El texto ya ha sido aceptado por algún tutor: desactívalo en lugar de borrarlo.");
        db.TextosLegales.Remove(t);
        await db.SaveChangesAsync(ct);
    }

    public async Task<List<TextoLegalVersionDto>> VersionesAsync(Guid uid, Guid id, CancellationToken ct)
    {
        await CargarGestionadoAsync(uid, id, ct);
        return await db.TextosLegalesVersiones.AsNoTracking().Where(v => v.TextoLegalId == id).OrderByDescending(v => v.Version)
            .Select(v => new TextoLegalVersionDto(v.Version, v.Titulo, v.Contenido, v.CreadoEn)).ToListAsync(ct);
    }

    // ───────── Tutores ─────────
    /// <summary>Textos activos de la organización en un proceso (miembros de la organización y tutores de sus jugadores).</summary>
    public async Task<List<TextoLegalDto>> VigentesAsync(Guid uid, Guid org, string? proceso, CancellationToken ct)
    {
        var puede = await acceso.EsAdminAsync(uid, ct) || await acceso.EsMiembroAsync(uid, org, ct)
            || await db.TutoresJugador.AnyAsync(x => x.TutorUsuarioId == uid && x.Jugador.OrganizacionId == org, ct);
        if (!puede) throw NegocioException.Prohibido();
        var q = db.TextosLegales.AsNoTracking().Where(t => t.OrganizacionId == org && t.Activo);
        if (!string.IsNullOrWhiteSpace(proceso)) q = q.Where(t => t.Proceso == proceso);
        return (await q.OrderBy(t => t.Proceso).ThenBy(t => t.Titulo).ToListAsync(ct)).Select(t => Dto(t, 0)).ToList();
    }

    /// <summary>
    /// Textos activos de las escuelas de mis hijos que aún no he aceptado en su versión vigente. Al editarse un texto
    /// ya firmado, su versión nueva aparece aquí de inmediato como pendiente.
    /// </summary>
    public async Task<List<TextoLegalPendienteDto>> PendientesAsync(Guid uid, Guid? jugador, string? proceso, CancellationToken ct)
    {
        var hijos = await db.TutoresJugador.AsNoTracking()
            .Where(x => x.TutorUsuarioId == uid && x.Jugador.OrganizacionId != null && (jugador == null || x.JugadorId == jugador))
            .Select(x => new { x.JugadorId, x.Jugador.Nombre, x.Jugador.Apellidos, Org = x.Jugador.OrganizacionId!.Value }).ToListAsync(ct);
        if (hijos.Count == 0) return [];
        var orgs = hijos.Select(h => h.Org).Distinct().ToList();
        var q = db.TextosLegales.AsNoTracking().Where(t => t.Activo && orgs.Contains(t.OrganizacionId));
        if (!string.IsNullOrWhiteSpace(proceso)) q = q.Where(t => t.Proceso == proceso);
        var textos = await q.OrderBy(t => t.Proceso).ThenBy(t => t.Titulo).ToListAsync(ct);
        var jugadores = hijos.Select(h => h.JugadorId).ToList();
        var textoIds = textos.Select(t => t.Id).ToList();
        var firmas = await db.AceptacionesTextoLegal.AsNoTracking().Where(a => jugadores.Contains(a.JugadorId) && textoIds.Contains(a.TextoLegalId))
            .Select(a => new { a.JugadorId, a.TextoLegalId, a.Version }).ToListAsync(ct);

        var res = new List<TextoLegalPendienteDto>();
        foreach (var h in hijos)
            foreach (var t in textos.Where(t => t.OrganizacionId == h.Org))
            {
                if (firmas.Any(f => f.JugadorId == h.JugadorId && f.TextoLegalId == t.Id && f.Version == t.Version)) continue;
                var firmadoAntes = firmas.Any(f => f.JugadorId == h.JugadorId && f.TextoLegalId == t.Id);
                res.Add(new TextoLegalPendienteDto(h.JugadorId, $"{h.Nombre} {h.Apellidos}".Trim(), t.Id, t.Titulo, t.Contenido, t.Proceso, t.Obligatorio, t.Version, firmadoAntes));
            }
        return res;
    }

    /// <summary>Acepta la versión vigente del texto en nombre del jugador. Un tutor no puede aceptar una versión que ya no es la vigente.</summary>
    public async Task AceptarAsync(Guid uid, Guid jugador, Guid textoId, int version, CancellationToken ct)
    {
        if (!await db.TutoresJugador.AnyAsync(x => x.JugadorId == jugador && x.TutorUsuarioId == uid, ct))
            throw NegocioException.Prohibido("Solo la madre, padre o tutor del jugador puede aceptar el texto.");
        var j = await db.Jugadores.AsNoTracking().FirstAsync(x => x.Id == jugador, ct);
        var t = await db.TextosLegales.AsNoTracking().FirstOrDefaultAsync(x => x.Id == textoId && x.OrganizacionId == j.OrganizacionId, ct)
            ?? throw NegocioException.NoEncontrado("Texto legal no encontrado.");
        if (!t.Activo) throw NegocioException.Invalido("El texto ya no está activo.");
        if (t.Version != version) throw NegocioException.Conflicto("TEXTO_NUEVA_VERSION", "El texto ha cambiado: vuelve a leerlo antes de aceptarlo.");
        if (await db.AceptacionesTextoLegal.AnyAsync(a => a.JugadorId == jugador && a.TextoLegalId == textoId && a.Version == version, ct)) return;
        db.AceptacionesTextoLegal.Add(new AceptacionTextoLegal
        {
            Id = Guid.NewGuid(), TextoLegalId = textoId, Version = version, JugadorId = jugador, TutorUsuarioId = uid, AceptadoEn = clock.GetUtcNow(),
        });
        await db.SaveChangesAsync(ct);
    }

    // ───────── Utilidades ─────────
    private async Task<TextoLegal> CargarGestionadoAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var t = await db.TextosLegales.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw NegocioException.NoEncontrado("Texto legal no encontrado.");
        await acceso.ExigirGestionaAsync(uid, t.OrganizacionId, ct);
        return t;
    }

    private static (string Titulo, string Contenido) Validar(GuardarTextoLegalRequest r)
    {
        var titulo = (r.Titulo ?? "").Trim();
        var contenido = (r.Contenido ?? "").Trim();
        if (titulo.Length is 0 or > 200) throw NegocioException.Invalido("El título es obligatorio (máximo 200 caracteres).");
        if (contenido.Length == 0) throw NegocioException.Invalido("El texto es obligatorio.");
        if (contenido.Length > 20000) throw NegocioException.Invalido("El texto es demasiado largo (máximo 20 000 caracteres).");
        if (!TextoLegal.Procesos.Contains(r.Proceso)) throw NegocioException.Invalido("Proceso no válido.");
        return (titulo, contenido);
    }

    private static TextoLegalDto Dto(TextoLegal t, int aceptaciones) =>
        new(t.Id, t.OrganizacionId, t.Titulo, t.Contenido, t.Proceso, t.Activo, t.Obligatorio, t.Version, t.CreadoEn, t.ActualizadoEn, aceptaciones);
}
