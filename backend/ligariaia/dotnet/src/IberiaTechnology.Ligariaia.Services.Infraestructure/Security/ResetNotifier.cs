using System.Net.Mail;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

public sealed class ResetOptions
{
    public const string Section = "Reset";
    /// <summary>URL de la pantalla de restablecer contraseña de la app/landing; recibe ?email=…&token=….</summary>
    public string UrlBase { get; set; } = "";
    /// <summary>Solo desarrollo: escribe el enlace en el log cuando no hay SMTP.</summary>
    public bool LogLinks { get; set; }
    public string SmtpHost { get; set; } = "";
    public int SmtpPort { get; set; } = 587;
    public string SmtpUser { get; set; } = "";
    public string SmtpPassword { get; set; } = "";
    public bool SmtpSsl { get; set; } = true;
    public string From { get; set; } = "";
    /// <summary>Servidor indicado y, si lleva usuario, también la contraseña.</summary>
    public bool SmtpListo => !string.IsNullOrWhiteSpace(SmtpHost) && (string.IsNullOrEmpty(SmtpUser) || !string.IsNullOrEmpty(SmtpPassword));
    /// <summary>URL de la app, para el correo de bienvenida.</summary>
    public string AppUrl { get; set; } = "";
    /// <summary>Página de registro de familias (recibe ?email=…).</summary>
    public string FamiliasUrl { get; set; } = "";
    /// <summary>Página de alta por invitación (entrenadores, jugadores, organizadores): recibe ?email=…&token=… y el ancla #registro.</summary>
    public string RegistroUrl { get; set; } = "";
}

public sealed class SmtpPasswordResetNotifier(IOptions<ResetOptions> options, ILogger<SmtpPasswordResetNotifier> log) : IPasswordResetNotifier
{
    public async Task EnviarAsync(Usuario usuario, string token, CancellationToken ct)
    {
        var o = options.Value;
        var enlace = $"{o.UrlBase}{(o.UrlBase.Contains('?') ? '&' : '?')}email={Uri.EscapeDataString(usuario.Email)}&token={Uri.EscapeDataString(token)}";

        if (!o.SmtpListo)
        {
            if (o.LogLinks) log.LogWarning("Enlace de recuperación para {Email}: {Enlace}", usuario.Email, enlace);
            else log.LogError("SMTP no configurado (Reset:SmtpHost/SmtpPassword): no se pudo enviar la recuperación de contraseña.");
            return;
        }

        using var msg = CorreosLigaria.RecuperarContrasena(usuario, enlace).ParaEnviar(o.From, usuario.Email);
        // Un fallo del SMTP no puede dar error solo cuando la cuenta existe: la delataría.
        try { await SmtpEnvio.EnviarAsync(o, msg, ct); }
        catch (Exception ex) { log.LogError(ex, "Falló el envío de la recuperación de contraseña."); }
    }
}
