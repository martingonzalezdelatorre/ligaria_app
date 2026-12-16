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
        if (!o.SmtpListo)
        {
            if (o.LogLinks) { log.LogWarning("Invitación de familia para {Email}: {Enlace}", email, enlace); return true; }
            log.LogError("SMTP no configurado (Reset:SmtpHost/SmtpPassword): no se pudo enviar la invitación a {Email}.", email);
            return false;
        }
        try
        {
            using var msg = CorreosLigaria.InvitacionFamilia(email, nombre, escuela, hijos, enlace).ParaEnviar(o.From, email);
            await SmtpEnvio.EnviarAsync(o, msg, ct);
            return true;
        }
        catch (Exception ex)
        {
            log.LogError(ex, "Falló el envío de la invitación a {Email}", email);
            return false;
        }
    }
}
