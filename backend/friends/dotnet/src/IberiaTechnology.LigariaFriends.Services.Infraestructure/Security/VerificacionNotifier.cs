using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;

public sealed class SmtpVerificacionCorreoNotifier(IOptions<ResetOptions> options, ILogger<SmtpVerificacionCorreoNotifier> log) : IVerificacionCorreoNotifier
{
    public async Task EnviarAsync(Usuario usuario, string token, CancellationToken ct)
    {
        var o = options.Value;
        var enlace = $"{o.UrlVerificacion}{(o.UrlVerificacion.Contains('?') ? '&' : '?')}email={Uri.EscapeDataString(usuario.Email)}&token={Uri.EscapeDataString(token)}";

        if (string.IsNullOrWhiteSpace(o.SmtpHost))
        {
            if (o.LogLinks) log.LogWarning("Enlace de verificación para {Email}: {Enlace}", usuario.Email, enlace);
            else throw new InvalidOperationException("SMTP no configurado (Reset:SmtpHost).");
            return;
        }

        try
        {
            await CorreoSmtp.EnviarAsync(o, usuario.Email,
                "Confirma tu cuenta de Ligaria Friends",
                $"Hola{(string.IsNullOrWhiteSpace(usuario.Nombre) ? "" : " " + usuario.Nombre)},\n\nPara activar tu cuenta abre este enlace (caduca en 24 horas):\n{enlace}\n\nSi no te has registrado tú, ignora este mensaje.", ct);
        }
        catch (Exception e) when (e is not OperationCanceledException)
        {
            log.LogError(e, "No se pudo enviar el correo de verificación.");
            throw;
        }
    }
}
