using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Auth;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Infrastructure;

/// <summary>Convierte los errores de negocio y de autenticación en respuestas ProblemDetails (title = mensaje, type = código).</summary>
public sealed class AuthExceptionHandler : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(HttpContext ctx, Exception ex, CancellationToken ct)
    {
        var (status, codigo) = ex switch
        {
            AuthException a => (a.Status, a.Codigo),
            NegocioException n => (n.Status, n.Codigo),
            _ => (0, ""),
        };
        if (status == 0) return false;
        ctx.Response.StatusCode = status;
        await ctx.Response.WriteAsJsonAsync(new ProblemDetails { Status = status, Title = ex.Message, Type = codigo }, ct);
        return true;
    }
}
