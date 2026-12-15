using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;

namespace IberiaTechnology.LigariaFriends.Services.API;

/// <summary>Envía por correo, cada minuto, los avisos de la bandeja que el usuario tiene activados por email.</summary>
public sealed class EnvioEmailsWorker(IServiceScopeFactory scopes, ILogger<EnvioEmailsWorker> log) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken ct)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromMinutes(1));
        do
        {
            try
            {
                using var scope = scopes.CreateScope();
                var (ok, ko) = await scope.ServiceProvider.GetRequiredService<NotificacionesService>().EnviarPendientesAsync(ct);
                if (ok + ko > 0) log.LogInformation("Avisos por email: {Ok} enviados, {Ko} con error.", ok, ko);
            }
            catch (Exception ex) when (!ct.IsCancellationRequested) { log.LogError(ex, "Fallo enviando los avisos por email."); }
        } while (await timer.WaitForNextTickAsync(ct).ConfigureAwait(false));
    }
}
