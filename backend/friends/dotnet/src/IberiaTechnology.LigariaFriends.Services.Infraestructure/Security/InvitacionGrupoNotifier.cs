using System.Net;
using System.Net.Mail;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;

/// <summary>Invitaciones a grupos por SMTP (mismo servidor que la recuperación de contraseña). Sin SMTP y con <c>LogLinks</c>, escribe el enlace en el log.</summary>
public sealed class SmtpInvitacionGrupoNotifier(IOptions<ResetOptions> options, ILogger<SmtpInvitacionGrupoNotifier> log) : IInvitacionGrupoNotifier
{
    public async Task EnviarAsync(string destino, string grupo, string invitador, string enlace, CancellationToken ct)
    {
        var o = options.Value;
        if (string.IsNullOrWhiteSpace(o.SmtpHost))
        {
            if (o.LogLinks) log.LogWarning("Invitación al grupo «{Grupo}» para {Destino}: {Enlace}", grupo, destino, enlace);
            else throw new InvalidOperationException("SMTP no configurado (Reset:SmtpHost).");
            return;
        }
        using var smtp = new SmtpClient(o.SmtpHost, o.SmtpPort) { EnableSsl = o.SmtpSsl };
        if (!string.IsNullOrEmpty(o.SmtpUser)) smtp.Credentials = new NetworkCredential(o.SmtpUser, o.SmtpPassword);
        using var msg = new MailMessage(o.From, destino)
        {
            Subject = $"{invitador} te invita al grupo «{grupo}» en Ligaria Friends",
            Body = $"{invitador} te ha invitado al grupo «{grupo}».\n\nÚnete desde este enlace:\n{enlace}\n\nSi no conoces a esta persona, ignora este mensaje.",
        };
        await smtp.SendMailAsync(msg, ct);
    }
}
