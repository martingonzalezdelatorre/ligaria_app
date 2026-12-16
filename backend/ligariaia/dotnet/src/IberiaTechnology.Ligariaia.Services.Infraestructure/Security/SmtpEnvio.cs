using System.Net.Mail;
using MailKit.Security;
using MimeKit;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

/// <summary>Envío SMTP con MailKit: el <c>SmtpClient</c> de .NET no admite SSL implícito (puerto 465).</summary>
internal static class SmtpEnvio
{
    public static async Task EnviarAsync(ResetOptions o, MailMessage mensaje, CancellationToken ct)
    {
        using var mime = MimeMessage.CreateFromMailMessage(mensaje);
        using var smtp = new MailKit.Net.Smtp.SmtpClient { Timeout = 15_000 };
        var seguridad = !o.SmtpSsl ? SecureSocketOptions.None
            : o.SmtpPort == 465 ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTls;
        await smtp.ConnectAsync(o.SmtpHost, o.SmtpPort, seguridad, ct);
        if (!string.IsNullOrEmpty(o.SmtpUser)) await smtp.AuthenticateAsync(o.SmtpUser, o.SmtpPassword, ct);
        await smtp.SendAsync(mime, ct);
        await smtp.DisconnectAsync(true, ct);
    }
}
