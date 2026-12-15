using System.Text.RegularExpressions;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Presentacion;

public sealed record SolicitarPresentacionRequest(
    string? Segmento, string? Nombre, string? Email, bool Consentimiento,
    string? Entidad, string? Telefono, string? Mensaje, string? Origen);

public sealed record SolicitudPresentacionDto(
    Guid Id, DateTimeOffset CreadoEn, string Segmento, string Nombre, string Email,
    string? Entidad, string? Telefono, string? Mensaje, string? Origen);

/// <summary>Formulario «Solicitar presentación» de la web pública: lo envía un visitante sin cuenta.</summary>
public sealed class PresentacionService(IAppDbContext db, Acceso acceso, TimeProvider clock)
{
    private static readonly Regex EmailRx = new(@"^[^@\s]+@[^@\s]+\.[^@\s]+$", RegexOptions.Compiled);
    private const int MaxPorCorreoYDia = 3;
    private const int MaxPorHora = 100;

    public async Task SolicitarAsync(SolicitarPresentacionRequest r, CancellationToken ct)
    {
        var segmento = (r.Segmento ?? "").Trim().ToUpperInvariant();
        if (!SolicitudPresentacion.Segmentos.Contains(segmento)) throw NegocioException.Invalido("El segmento no es válido.");
        var nombre = (r.Nombre ?? "").Trim();
        if (nombre.Length is 0 or > 160) throw NegocioException.Invalido("El nombre es obligatorio.");
        var mail = (r.Email ?? "").Trim().ToLowerInvariant();
        if (mail.Length > 254 || !EmailRx.IsMatch(mail)) throw NegocioException.Invalido("El correo no es válido.");
        if (!r.Consentimiento) throw NegocioException.Invalido("Hay que aceptar el tratamiento de datos.");

        // Límites básicos anti-abuso: por correo y global.
        var ahora = clock.GetUtcNow();
        var hoy = ahora.AddDays(-1);
        var hora = ahora.AddHours(-1);
        if (await db.SolicitudesPresentacion.CountAsync(s => s.Email == mail && s.CreadoEn > hoy, ct) >= MaxPorCorreoYDia
            || await db.SolicitudesPresentacion.CountAsync(s => s.CreadoEn > hora, ct) >= MaxPorHora)
            throw new NegocioException("DEMASIADAS_SOLICITUDES", "Demasiadas solicitudes, inténtalo más tarde.", 429);

        db.SolicitudesPresentacion.Add(new SolicitudPresentacion
        {
            Id = Guid.NewGuid(), CreadoEn = ahora, Segmento = segmento, Nombre = nombre, Email = mail,
            Entidad = Recortar(r.Entidad, 200), Telefono = Recortar(r.Telefono, 40),
            Mensaje = Recortar(r.Mensaje, 2000), Consentimiento = true, Origen = Recortar(r.Origen, 200),
        });
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Solo el administrador de la plataforma las lee.</summary>
    public async Task<List<SolicitudPresentacionDto>> ListarAsync(Guid uid, CancellationToken ct)
    {
        if (!await acceso.EsAdminAsync(uid, ct)) throw NegocioException.Prohibido("Solo el administrador de la plataforma puede hacer esto.");
        return await db.SolicitudesPresentacion.AsNoTracking().OrderByDescending(s => s.CreadoEn)
            .Select(s => new SolicitudPresentacionDto(s.Id, s.CreadoEn, s.Segmento, s.Nombre, s.Email, s.Entidad, s.Telefono, s.Mensaje, s.Origen))
            .ToListAsync(ct);
    }

    private static string? Recortar(string? s, int max)
    {
        var t = s?.Trim();
        return string.IsNullOrEmpty(t) ? null : t.Length > max ? t[..max] : t;
    }
}
