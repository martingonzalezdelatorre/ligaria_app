using IberiaTechnology.LigariaFriends.Services.Application.Auth;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;

namespace IberiaTechnology.LigariaFriends.Services.API.Infrastructure;

public sealed class AuthExceptionHandler : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(HttpContext ctx, Exception ex, CancellationToken ct)
    {
        if (ex is not AuthException a) return false;
        ctx.Response.StatusCode = a.Status;
        await ctx.Response.WriteAsJsonAsync(new ProblemDetails
        {
            Status = a.Status, Title = a.Message, Type = a.Codigo,
        }, ct);
        return true;
    }
}
