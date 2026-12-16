using System.Net.Mail;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

/// <summary>Invitación a entrenadores, jugadores y organizadores por SMTP. El enlace lleva el correo y el token de invitación.</summary>
public sealed class SmtpInvitacionNotifier(IOptions<ResetOptions> options, IInvitacionTokens tokens, ILogger<SmtpInvitacionNotifier> log) : IInvitacionNotifier
{
    public async Task<bool> EnviarAsync(string email, string escuela, string descripcion, CancellationToken ct)
    {
        var o = options.Value;
        var baseUrl = (string.IsNullOrWhiteSpace(o.RegistroUrl) ? "https://escuelas.ligaria.es/" : o.RegistroUrl).Split('#')[0];
        var enlace = $"{baseUrl}{(baseUrl.Contains('?') ? '&' : '?')}email={Uri.EscapeDataString(email)}&token={tokens.Crear(email)}#registro";
        if (!o.SmtpListo)
        {
            if (o.LogLinks) { log.LogWarning("Invitación para {Email}: {Enlace}", email, enlace); return true; }
            log.LogError("SMTP no configurado (Reset:SmtpHost/SmtpPassword): no se pudo enviar la invitación a {Email}.", email);
            return false;
        }
        try
        {
            using var msg = CorreosLigaria.Invitacion(email, escuela, descripcion, enlace).ParaEnviar(o.From, email);
            await SmtpEnvio.EnviarAsync(o, msg, ct);
            return true;
        }
        catch (Exception ex)
        {
            log.LogError(ex, "Falló el envío de la invitación a {Email}", email);
            return false;
        }
    }
}
