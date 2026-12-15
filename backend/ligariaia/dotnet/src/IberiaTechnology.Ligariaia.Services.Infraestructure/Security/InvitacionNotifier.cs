using System.Net;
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
        if (string.IsNullOrWhiteSpace(o.SmtpHost))
        {
            if (o.LogLinks) { log.LogWarning("Invitación para {Email}: {Enlace}", email, enlace); return true; }
            log.LogError("SMTP no configurado (Reset:SmtpHost): no se pudo enviar la invitación a {Email}.", email);
            return false;
        }
        try
        {
            using var smtp = new SmtpClient(o.SmtpHost, o.SmtpPort) { EnableSsl = o.SmtpSsl };
            if (!string.IsNullOrEmpty(o.SmtpUser)) smtp.Credentials = new NetworkCredential(o.SmtpUser, o.SmtpPassword);
            using var msg = new MailMessage(o.From, email)
            {
                Subject = $"{escuela} te invita a Ligaria",
                Body = $"Hola:\n\n{escuela} te ha invitado a Ligaria como {descripcion}.\n\n"
                       + $"Crea tu cuenta con este mismo correo desde este enlace personal (no lo compartas):\n{enlace}\n\n"
                       + "Si ya tienes cuenta con este correo, no necesitas hacer nada: la invitación ya está en ella.\n",
            };
            await smtp.SendMailAsync(msg, ct);
            return true;
        }
        catch (Exception ex)
        {
            log.LogError(ex, "Falló el envío de la invitación a {Email}", email);
            return false;
        }
    }
}
