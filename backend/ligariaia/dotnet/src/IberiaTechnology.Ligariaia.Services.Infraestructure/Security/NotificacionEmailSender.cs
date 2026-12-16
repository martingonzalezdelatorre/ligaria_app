using System.Net.Mail;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

/// <summary>Avisos por correo con el mismo SMTP que la recuperación de contraseña. Sin SMTP y con <c>LogLinks</c>, los escribe en el log.</summary>
public sealed class SmtpNotificacionEmailSender(IOptions<ResetOptions> options, ILogger<SmtpNotificacionEmailSender> log) : INotificacionEmailSender
{
    public bool Disponible => options.Value.SmtpListo || options.Value.LogLinks;

    public async Task EnviarAsync(string destino, string titulo, string cuerpo, CancellationToken ct)
    {
        var o = options.Value;
        if (!o.SmtpListo)
        {
            log.LogWarning("Aviso por email para {Destino}: {Titulo} — {Cuerpo}", destino, titulo, cuerpo);
            return;
        }
        using var msg = new MailMessage(o.From, destino)
        {
            Subject = titulo,
            Body = $"{cuerpo}\n\nPuedes desactivar estos avisos por email en los ajustes de notificaciones de la app.",
        };
        await SmtpEnvio.EnviarAsync(o, msg, ct);
    }
}
