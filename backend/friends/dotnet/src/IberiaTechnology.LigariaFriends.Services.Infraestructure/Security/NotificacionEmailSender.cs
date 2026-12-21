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
        await CorreoSmtp.EnviarAsync(o, destino,
            titulo,
            $"{cuerpo}\n\nPuedes desactivar estos avisos por email en los ajustes de notificaciones de la app.", ct);
    }
}
