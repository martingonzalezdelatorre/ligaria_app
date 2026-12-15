using System.Net;
using System.Net.Mail;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

/// <summary>Invitación a familias por SMTP (mismas credenciales que la recuperación de contraseña). El enlace lleva el correo ya escrito y el token que demuestra que la invitación llegó a ese buzón.</summary>
public sealed class SmtpInvitacionFamiliaNotifier(IOptions<ResetOptions> options, IInvitacionTokens tokens, ILogger<SmtpInvitacionFamiliaNotifier> log) : IInvitacionFamiliaNotifier
{
    public async Task<bool> EnviarAsync(string email, string? nombre, string escuela, IReadOnlyList<string> hijos, CancellationToken ct)
    {
        var o = options.Value;
        var baseUrl = string.IsNullOrWhiteSpace(o.FamiliasUrl) ? "https://escuelas.ligaria.es/familias.html" : o.FamiliasUrl;
        var enlace = $"{baseUrl}{(baseUrl.Contains('?') ? '&' : '?')}email={Uri.EscapeDataString(email)}&token={tokens.Crear(email)}";
        if (string.IsNullOrWhiteSpace(o.SmtpHost))
        {
            if (o.LogLinks) { log.LogWarning("Invitación de familia para {Email}: {Enlace}", email, enlace); return true; }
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
                Body = $"Hola{(string.IsNullOrWhiteSpace(nombre) ? "" : " " + nombre)}:\n\n{escuela} te ha dado de alta como madre, padre o tutor de:\n"
                       + string.Join("\n", hijos.Select(h => $"  - {h}"))
                       + $"\n\nCrea tu cuenta con este mismo correo y quedarán asociados a ella:\n{enlace}\n",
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
