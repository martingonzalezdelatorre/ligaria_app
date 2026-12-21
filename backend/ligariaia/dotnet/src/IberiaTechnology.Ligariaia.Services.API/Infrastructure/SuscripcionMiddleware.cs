using System.Security.Claims;
using IberiaTechnology.Ligariaia.Services.Application.Suscripciones;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.Ligariaia.Services.API.Infrastructure;

/// <summary>
/// Solo lectura cuando la suscripción de la organización ha caducado: las escrituras (POST/PUT/PATCH/DELETE) se rechazan con
/// 402 y código SUSCRIPCION_CADUCADA, salvo las que protegen derechos de las personas (ver <see cref="ReglasSuscripcion"/>).
/// Va después de la autenticación: las peticiones anónimas no se tocan.
/// </summary>
public sealed class SuscripcionMiddleware(RequestDelegate next)
{
    public async Task InvokeAsync(HttpContext ctx, SuscripcionService suscripciones)
    {
        var ruta = ctx.Request.Path.Value ?? "";
        if (ReglasSuscripcion.Escribe(ctx.Request.Method) && !ReglasSuscripcion.RutaExenta(ruta) && UsuarioId(ctx.User) is { } uid
            && await suscripciones.EscrituraBloqueadaAsync(uid, ReglasSuscripcion.OrganizacionDeRuta(ruta), ctx.RequestAborted))
        {
            ctx.Response.StatusCode = StatusCodes.Status402PaymentRequired;
            await ctx.Response.WriteAsJsonAsync(new ProblemDetails
            {
                Status = StatusCodes.Status402PaymentRequired,
                Type = "SUSCRIPCION_CADUCADA",
                Title = "La suscripción de tu organización ha caducado: solo se puede consultar. Contacta con el responsable para renovarla.",
            }, ctx.RequestAborted);
            return;
        }
        await next(ctx);
    }

    private static Guid? UsuarioId(ClaimsPrincipal u) =>
        u.Identity?.IsAuthenticated == true && Guid.TryParse(u.FindFirstValue(ClaimTypes.NameIdentifier) ?? u.FindFirstValue("sub"), out var id) ? id : null;
}
