using System.Text.RegularExpressions;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Suscripciones;

public enum EstadoSuscripcion { Exenta, Prueba, Activa, Caducada }

/// <summary>Tarifas y reglas de la suscripción (las mismas que anuncia la web).</summary>
public static class Planes
{
    public const int DiasPrueba = 30;
    public const int CupoFundador = 10;

    /// <summary>Precio mensual en euros; el anual cuesta 299 € por 12 meses.</summary>
    public static decimal PrecioMensual(PlanTipo p) => p switch { PlanTipo.Mensual => 29.90m, PlanTipo.Fundador => 19.90m, _ => 0m };
    public const decimal PrecioAnual = 299m;

    public static bool DePago(PlanTipo p) => p is PlanTipo.Mensual or PlanTipo.Anual or PlanTipo.Fundador;
    public static int MesesPorDefecto(PlanTipo p) => p == PlanTipo.Anual ? 12 : 1;

    public static decimal Importe(PlanTipo p, int meses) =>
        p == PlanTipo.Anual ? Math.Round(PrecioAnual * meses / 12m, 2) : PrecioMensual(p) * meses;

    public static EstadoSuscripcion Estado(Organizacion o, DateTimeOffset ahora) => o.Plan switch
    {
        PlanTipo.Exento => EstadoSuscripcion.Exenta,
        PlanTipo.Prueba => o.PruebaHasta is { } p && ahora < p ? EstadoSuscripcion.Prueba : EstadoSuscripcion.Caducada,
        _ => o.SuscripcionHasta is { } s && ahora < s ? EstadoSuscripcion.Activa : EstadoSuscripcion.Caducada,
    };

    /// <summary>Fecha en la que termina el periodo vigente (prueba o pagado); null si no hay límite.</summary>
    public static DateTimeOffset? Hasta(Organizacion o) => o.Plan switch
    {
        PlanTipo.Exento => null,
        PlanTipo.Prueba => o.PruebaHasta,
        _ => o.SuscripcionHasta,
    };

    /// <summary>Días que quedan (0 si ya terminó); null si no hay límite.</summary>
    public static int? DiasRestantes(Organizacion o, DateTimeOffset ahora) =>
        Hasta(o) is { } h ? Math.Max(0, (int)Math.Ceiling((h - ahora).TotalDays)) : null;
}

/// <summary>
/// Qué peticiones siguen permitidas cuando la suscripción de una organización ha caducado. Con la suscripción caducada la
/// organización pasa a solo lectura (GET), pero las personas conservan sus derechos: acceso a la cuenta, RGPD, consentimientos
/// y avisos legales no se bloquean nunca.
/// </summary>
public static class ReglasSuscripcion
{
    private static readonly Regex Exentas = new(
        @"^/api/(auth|notificaciones|publico|admin|suscripcion)(/|$)" +
        @"|^/api/(mi-cuenta|mi-perfil)$" +
        @"|^/api/jugadores/[^/]+/(consentimiento|datos)$" +
        @"|^/api/jugadores/[^/]+/textos-legales/[^/]+$",
        RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly Regex DeOrganizacion = new(@"^/api/organizaciones/(?<id>[0-9a-fA-F-]{36})(/|$)", RegexOptions.Compiled);

    public static bool Escribe(string metodo) =>
        metodo.Equals("POST", StringComparison.OrdinalIgnoreCase) || metodo.Equals("PUT", StringComparison.OrdinalIgnoreCase) ||
        metodo.Equals("PATCH", StringComparison.OrdinalIgnoreCase) || metodo.Equals("DELETE", StringComparison.OrdinalIgnoreCase);

    public static bool RutaExenta(string ruta) => Exentas.IsMatch(Normalizar(ruta));

    /// <summary>Organización a la que se refiere la ruta (<c>/api/organizaciones/{id}/…</c>), si la hay.</summary>
    public static Guid? OrganizacionDeRuta(string ruta) =>
        DeOrganizacion.Match(Normalizar(ruta)) is { Success: true } m && Guid.TryParse(m.Groups["id"].Value, out var id) ? id : null;

    private static string Normalizar(string ruta) => ruta.Length > 1 ? ruta.TrimEnd('/') : ruta;
}

public sealed record SuscripcionDto(Guid OrganizacionId, string Organizacion, string Plan, string Estado, DateTimeOffset? Hasta, int? DiasRestantes, bool Gestiona);

public sealed record SuscripcionAdminDto(
    Guid OrganizacionId, string Nombre, string Tipo, string? Ciudad, bool Activa, string Plan, string Estado,
    DateTimeOffset? PruebaHasta, DateTimeOffset? SuscripcionHasta, int? DiasRestantes, string? Nota, DateTimeOffset? UltimoPago);

public sealed record ResumenSuscripciones(List<SuscripcionAdminDto> Organizaciones, int FundadoresUsados, int CupoFundador);

/// <param name="Plan">EXENTO, PRUEBA, MENSUAL, ANUAL o FUNDADOR.</param>
public sealed record CambiarSuscripcionRequest(string Plan, DateTimeOffset? PruebaHasta, DateTimeOffset? SuscripcionHasta, string? Nota);

/// <param name="Plan">MENSUAL, ANUAL o FUNDADOR.</param>
/// <param name="Importe">Si no se indica, el de la tarifa.</param>
/// <param name="Meses">Si no se indica, 12 para ANUAL y 1 para el resto.</param>
public sealed record RegistrarPagoRequest(string Plan, decimal? Importe, string? Referencia, int? Meses);

public sealed record PagoDto(Guid Id, DateTimeOffset Fecha, string Plan, decimal Importe, DateTimeOffset PeriodoDesde, DateTimeOffset PeriodoHasta, string? Referencia);

/// <summary>Suscripciones por organización: consulta para sus responsables, gestión para el administrador de la plataforma y bloqueo de escrituras.</summary>
public sealed class SuscripcionService(IAppDbContext db, Acceso acceso, TimeProvider clock)
{
    private static readonly string[] RolesGestion = ["ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS"];

    private async Task ExigirAdminAsync(Guid uid, CancellationToken ct)
    {
        if (!await acceso.EsAdminAsync(uid, ct)) throw NegocioException.Prohibido("Solo el administrador de la plataforma puede hacer esto.");
    }

    // ───────── Consulta para el usuario ─────────

    /// <summary>Estado de la suscripción de cada organización a la que pertenece el usuario.</summary>
    public async Task<List<SuscripcionDto>> MisSuscripcionesAsync(Guid uid, CancellationToken ct)
    {
        var ahora = clock.GetUtcNow();
        var asignaciones = await db.AsignacionesRol.AsNoTracking()
            .Where(a => a.UsuarioId == uid && a.OrganizacionId != null)
            .Select(a => new { Org = a.OrganizacionId!.Value, a.Rol.Codigo }).ToListAsync(ct);
        var ids = asignaciones.Select(a => a.Org).Distinct().ToList();
        var orgs = await db.Organizaciones.AsNoTracking().Where(o => ids.Contains(o.Id)).OrderBy(o => o.Nombre).ToListAsync(ct);
        return orgs.Select(o => new SuscripcionDto(
            o.Id, o.Nombre, o.Plan.ToCodigo(), Planes.Estado(o, ahora).ToCodigo(), Planes.Hasta(o), Planes.DiasRestantes(o, ahora),
            asignaciones.Any(a => a.Org == o.Id && RolesGestion.Contains(a.Codigo)))).ToList();
    }

    // ───────── Bloqueo suave ─────────

    /// <summary>
    /// ¿Debe rechazarse una escritura de este usuario? Si la petición indica la organización, solo importa esa (y solo si el
    /// usuario es miembro: a los demás ya los rechaza la autorización normal). Si no la indica, se bloquea cuando TODAS las
    /// organizaciones del usuario están caducadas. El administrador de la plataforma nunca se bloquea.
    /// </summary>
    public async Task<bool> EscrituraBloqueadaAsync(Guid uid, Guid? organizacion, CancellationToken ct)
    {
        var propias = await db.AsignacionesRol.AsNoTracking()
            .Where(a => a.UsuarioId == uid && a.OrganizacionId != null).Select(a => a.OrganizacionId!.Value).Distinct().ToListAsync(ct);
        if (propias.Count == 0) return false;
        if (organizacion is { } org && !propias.Contains(org)) return false;
        if (await acceso.EsAdminAsync(uid, ct)) return false;

        var ahora = clock.GetUtcNow();
        var ids = organizacion is { } o ? [o] : propias;
        var orgs = await db.Organizaciones.AsNoTracking().Where(x => ids.Contains(x.Id)).ToListAsync(ct);
        return orgs.Count > 0 && orgs.All(x => Planes.Estado(x, ahora) == EstadoSuscripcion.Caducada);
    }

    // ───────── Administración de la plataforma ─────────

    public async Task<ResumenSuscripciones> ResumenAsync(Guid uid, CancellationToken ct)
    {
        await ExigirAdminAsync(uid, ct);
        var ahora = clock.GetUtcNow();
        var orgs = await db.Organizaciones.AsNoTracking().OrderBy(o => o.Nombre).ToListAsync(ct);
        var pagos = (await db.PagosSuscripcion.AsNoTracking().GroupBy(p => p.OrganizacionId)
            .Select(g => new { Org = g.Key, Ultimo = g.Max(p => p.Fecha) }).ToListAsync(ct)).ToDictionary(x => x.Org, x => x.Ultimo);
        var filas = orgs.Select(o => new SuscripcionAdminDto(
            o.Id, o.Nombre, o.Tipo.ToCodigo(), o.Ciudad, o.Activa, o.Plan.ToCodigo(), Planes.Estado(o, ahora).ToCodigo(),
            o.PruebaHasta, o.SuscripcionHasta, Planes.DiasRestantes(o, ahora), o.NotaFacturacion,
            pagos.TryGetValue(o.Id, out var p) ? p : null)).ToList();
        return new ResumenSuscripciones(filas, orgs.Count(o => o.Plan == PlanTipo.Fundador), Planes.CupoFundador);
    }

    public async Task CambiarAsync(Guid uid, Guid orgId, CambiarSuscripcionRequest r, CancellationToken ct)
    {
        await ExigirAdminAsync(uid, ct);
        var o = await db.Organizaciones.FirstOrDefaultAsync(x => x.Id == orgId, ct) ?? throw NegocioException.NoEncontrado("Organización no encontrada.");
        var plan = CodigosParse.DeCodigo<PlanTipo>(r.Plan) ?? throw NegocioException.Invalido("Plan no válido (EXENTO, PRUEBA, MENSUAL, ANUAL o FUNDADOR).");
        var nota = string.IsNullOrWhiteSpace(r.Nota) ? null : r.Nota.Trim();
        if (nota is { Length: > 500 }) throw NegocioException.Invalido("La nota es demasiado larga (máximo 500 caracteres).");
        var ahora = clock.GetUtcNow();

        switch (plan)
        {
            case PlanTipo.Prueba:
                o.PruebaHasta = r.PruebaHasta ?? ahora.AddDays(Planes.DiasPrueba);
                break;
            case PlanTipo.Exento:
                break;
            default:
                if (r.SuscripcionHasta is null && o.SuscripcionHasta is null)
                    throw NegocioException.Invalido("Indica hasta cuándo está pagado el plan, o registra un pago.");
                if (r.SuscripcionHasta is { } h) o.SuscripcionHasta = h;
                break;
        }
        await ExigirCupoFundadorAsync(plan, o.Id, ct);
        o.Plan = plan;
        o.NotaFacturacion = nota;
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Registra un pago y amplía el periodo pagado desde el fin del vigente (o desde hoy si ya caducó).</summary>
    public async Task<PagoDto> RegistrarPagoAsync(Guid uid, Guid orgId, RegistrarPagoRequest r, CancellationToken ct)
    {
        await ExigirAdminAsync(uid, ct);
        var o = await db.Organizaciones.FirstOrDefaultAsync(x => x.Id == orgId, ct) ?? throw NegocioException.NoEncontrado("Organización no encontrada.");
        var plan = CodigosParse.DeCodigo<PlanTipo>(r.Plan);
        if (plan is not { } p || !Planes.DePago(p)) throw NegocioException.Invalido("El plan de un pago debe ser MENSUAL, ANUAL o FUNDADOR.");
        var meses = r.Meses ?? Planes.MesesPorDefecto(p);
        if (meses is < 1 or > 24) throw NegocioException.Invalido("Los meses deben estar entre 1 y 24.");
        var importe = r.Importe ?? Planes.Importe(p, meses);
        if (importe is < 0 or > 100000) throw NegocioException.Invalido("Importe no válido.");
        var referencia = string.IsNullOrWhiteSpace(r.Referencia) ? null : r.Referencia.Trim();
        if (referencia is { Length: > 120 }) throw NegocioException.Invalido("La referencia es demasiado larga (máximo 120 caracteres).");
        await ExigirCupoFundadorAsync(p, o.Id, ct);

        var ahora = clock.GetUtcNow();
        // Se encadena tras el periodo pagado vigente; la prueba no cuenta (el primer pago empieza hoy).
        var desde = Planes.DePago(o.Plan) && o.SuscripcionHasta is { } vigente && vigente > ahora ? vigente : ahora;
        var hasta = desde.AddMonths(meses);
        o.Plan = p;
        o.SuscripcionHasta = hasta;
        var pago = new PagoSuscripcion
        {
            Id = Guid.NewGuid(), OrganizacionId = o.Id, Fecha = ahora, Plan = p, Importe = importe,
            PeriodoDesde = desde, PeriodoHasta = hasta, Referencia = referencia, RegistradoPor = uid,
        };
        db.PagosSuscripcion.Add(pago);
        await db.SaveChangesAsync(ct);
        return new PagoDto(pago.Id, pago.Fecha, p.ToCodigo(), pago.Importe, pago.PeriodoDesde, pago.PeriodoHasta, pago.Referencia);
    }

    public async Task<List<PagoDto>> PagosAsync(Guid uid, Guid orgId, CancellationToken ct)
    {
        await ExigirAdminAsync(uid, ct);
        var l = await db.PagosSuscripcion.AsNoTracking().Where(p => p.OrganizacionId == orgId).OrderByDescending(p => p.Fecha).ToListAsync(ct);
        return l.Select(p => new PagoDto(p.Id, p.Fecha, p.Plan.ToCodigo(), p.Importe, p.PeriodoDesde, p.PeriodoHasta, p.Referencia)).ToList();
    }

    /// <summary>El cupo de «Club fundador» (10 organizaciones) se controla en el servidor.</summary>
    private async Task ExigirCupoFundadorAsync(PlanTipo plan, Guid orgId, CancellationToken ct)
    {
        if (plan != PlanTipo.Fundador) return;
        var usados = await db.Organizaciones.CountAsync(o => o.Plan == PlanTipo.Fundador && o.Id != orgId, ct);
        if (usados >= Planes.CupoFundador)
            throw NegocioException.Conflicto("CUPO_FUNDADOR_AGOTADO", $"Ya hay {Planes.CupoFundador} clubes fundadores: el cupo está agotado.");
    }
}
