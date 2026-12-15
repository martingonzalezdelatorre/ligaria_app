using System.Net;
using System.Net.Mail;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;

/// <summary>Avisos por correo con el mismo SMTP que la recuperación de contraseña. Sin SMTP y con <c>LogLinks</c>, los escribe en el log.</summary>
public sealed class SmtpNotificacionEmailSender(IOptions<ResetOptions> options, ILogger<SmtpNotificacionEmailSender> log) : INotificacionEmailSender
{
    public bool Disponible => !string.IsNullOrWhiteSpace(options.Value.SmtpHost) || options.Value.LogLinks;

    public async Task EnviarAsync(string destino, string titulo, string cuerpo, CancellationToken ct)
    {
        var o = options.Value;
        if (string.IsNullOrWhiteSpace(o.SmtpHost))
        {
            log.LogWarning("Aviso por email para {Destino}: {Titulo} — {Cuerpo}", destino, titulo, cuerpo);
            return;
        }
        using var smtp = new SmtpClient(o.SmtpHost, o.SmtpPort) { EnableSsl = o.SmtpSsl };
        if (!string.IsNullOrEmpty(o.SmtpUser)) smtp.Credentials = new NetworkCredential(o.SmtpUser, o.SmtpPassword);
        using var msg = new MailMessage(o.From, destino)
        {
            Subject = titulo,
            Body = $"{cuerpo}\n\nPuedes desactivar estos avisos por email en los ajustes de notificaciones de la app.",
        };
        await smtp.SendMailAsync(msg, ct);
    }
}
