using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

/// <summary>Correo de bienvenida al registrar una escuela, ayuntamiento u organizador. Nunca hace fallar el alta.</summary>
public sealed class SmtpBienvenidaNotifier(IOptions<ResetOptions> options, ILogger<SmtpBienvenidaNotifier> log) : IBienvenidaNotifier
{
    public async Task EnviarAsync(string email, string? nombre, string entidad, CancellationToken ct)
    {
        var o = options.Value;
        if (!o.SmtpListo)
        {
            log.LogWarning("SMTP no configurado: no se envía la bienvenida a {Email}.", email);
            return;
        }
        try
        {
            var appUrl = string.IsNullOrWhiteSpace(o.AppUrl) ? "https://app-escuelas.ligaria.es/" : o.AppUrl;
            using var msg = CorreosLigaria.Bienvenida(email, nombre, entidad, appUrl).ParaEnviar(o.From, email);
            await SmtpEnvio.EnviarAsync(o, msg, ct);
        }
        catch (Exception ex)
        {
            log.LogError(ex, "Falló el envío de la bienvenida a {Email}", email);
        }
    }
}
