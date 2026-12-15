using System.Text.Json;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;

/// <summary>Bandeja de avisos del usuario, preferencias y envío de los avisos por correo.</summary>
public sealed class NotificacionesService(IAppDbContext db, INotificacionEmailSender email, TimeProvider clock)
{
    public const int LoteEmail = 50, MaxIntentos = 5;

    private static JsonElement Json(string s)
    {
        try { return JsonDocument.Parse(string.IsNullOrWhiteSpace(s) ? "{}" : s).RootElement.Clone(); }
        catch (JsonException) { return JsonDocument.Parse("{}").RootElement.Clone(); }
    }

    public async Task<List<NotificacionDto>> ListarAsync(Guid uid, int limite, CancellationToken ct)
    {
        var f = await db.Notificaciones.AsNoTracking().Where(n => n.UsuarioId == uid).OrderByDescending(n => n.CreatedAt).Take(Math.Clamp(limite, 1, 200)).ToListAsync(ct);
        return f.Select(n => new NotificacionDto(n.Id, n.Tipo, n.Titulo, n.Cuerpo, Json(n.Datos), n.LeidaAt, n.CreatedAt)).ToList();
    }

    public async Task MarcarLeidaAsync(Guid uid, Guid id, CancellationToken ct)
    {
        var n = await db.Notificaciones.FirstOrDefaultAsync(x => x.Id == id && x.UsuarioId == uid, ct);
        if (n is null || n.LeidaAt is not null) return;
        n.LeidaAt = clock.GetUtcNow();
        await db.SaveChangesAsync(ct);
    }

    public async Task MarcarTodasLeidasAsync(Guid uid, CancellationToken ct)
    {
        var ahora = clock.GetUtcNow();
        foreach (var n in await db.Notificaciones.Where(x => x.UsuarioId == uid && x.LeidaAt == null).ToListAsync(ct)) n.LeidaAt = ahora;
        await db.SaveChangesAsync(ct);
    }

    public async Task<List<PreferenciaDto>> PreferenciasAsync(Guid uid, CancellationToken ct) =>
        await db.NotificacionesPreferencias.AsNoTracking().Where(p => p.UsuarioId == uid).Select(p => new PreferenciaDto(p.Tipo, p.App, p.Email)).ToListAsync(ct);

    public async Task GuardarPreferenciaAsync(Guid uid, string tipo, GuardarPreferenciaRequest r, CancellationToken ct)
    {
        tipo = (tipo ?? "").Trim();
        if (tipo.Length is 0 or > 60) throw NegocioException.Invalido("Tipo de aviso no válido.");
        var p = await db.NotificacionesPreferencias.FirstOrDefaultAsync(x => x.UsuarioId == uid && x.Tipo == tipo, ct);
        if (p is null) db.NotificacionesPreferencias.Add(p = new NotificacionPreferencia { UsuarioId = uid, Tipo = tipo });
        p.App = r.App; p.Email = r.Email;
        await db.SaveChangesAsync(ct);
    }

    /// <summary>Envía por correo los avisos pendientes (o con error y pocos intentos). Devuelve (enviados, errores).</summary>
    public async Task<(int Enviados, int Errores)> EnviarPendientesAsync(CancellationToken ct)
    {
        if (!email.Disponible) return (0, 0);
        var pendientes = await db.Notificaciones
            .Where(n => (n.EmailEstado == Notificacion.EmailPendiente || n.EmailEstado == Notificacion.EmailError) && n.EmailIntentos < MaxIntentos)
            .OrderBy(n => n.CreatedAt).Take(LoteEmail).ToListAsync(ct);
        int ok = 0, ko = 0;
        foreach (var n in pendientes)
        {
            n.EmailIntentos++; // reserva el intento antes de enviar: si el proceso cae no se reenvía sin límite
            await db.SaveChangesAsync(ct);
            try
            {
                var destino = await db.Usuarios.Where(u => u.Id == n.UsuarioId).Select(u => u.Email).FirstOrDefaultAsync(ct);
                if (string.IsNullOrWhiteSpace(destino)) throw new InvalidOperationException("Usuario sin email.");
                await email.EnviarAsync(destino, n.Titulo, n.Cuerpo, ct);
                n.EmailEstado = Notificacion.EmailEnviado; n.EmailEnviadoAt = clock.GetUtcNow(); ok++;
            }
            catch (Exception) when (!ct.IsCancellationRequested) { n.EmailEstado = Notificacion.EmailError; ko++; }
            await db.SaveChangesAsync(ct);
        }
        return (ok, ko);
    }
}
