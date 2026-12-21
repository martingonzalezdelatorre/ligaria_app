using MailKit.Net.Smtp;
using MailKit.Security;
using MimeKit;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;

/// <summary>Envío SMTP común. Puerto 465 = TLS desde el inicio; en el resto, STARTTLS si <c>SmtpSsl</c>.</summary>
internal static class CorreoSmtp
{
    public static async Task EnviarAsync(ResetOptions o, string destino, string asunto, string cuerpo, CancellationToken ct)
    {
        var msg = new MimeMessage { Subject = asunto, Body = new TextPart("plain") { Text = cuerpo } };
        msg.From.Add(MailboxAddress.Parse(o.From));
        msg.To.Add(MailboxAddress.Parse(destino));

        using var smtp = new SmtpClient { Timeout = 20_000 };
        var seguridad = o.SmtpPort == 465 ? SecureSocketOptions.SslOnConnect
            : o.SmtpSsl ? SecureSocketOptions.StartTls : SecureSocketOptions.None;
        await smtp.ConnectAsync(o.SmtpHost, o.SmtpPort, seguridad, ct);
        if (!string.IsNullOrEmpty(o.SmtpUser)) await smtp.AuthenticateAsync(o.SmtpUser, o.SmtpPassword, ct);
        await smtp.SendAsync(msg, ct);
        await smtp.DisconnectAsync(true, ct);
    }
}
