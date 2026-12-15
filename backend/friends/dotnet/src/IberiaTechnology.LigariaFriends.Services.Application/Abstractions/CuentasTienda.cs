using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Abstractions;

/// <summary>Las cuentas de tienda solo gestionan su comercio: no usan grupos, amigos, mensajes, ligas ni amistosos (migración 0027 de Supabase).</summary>
public static class CuentasTienda
{
    public const string Mensaje = "Las cuentas de tienda no pueden usar las funciones de jugador.";

    public static Task<bool> EsTiendaAsync(this IAppDbContext db, Guid usuario, CancellationToken ct) =>
        db.Usuarios.AnyAsync(u => u.Id == usuario && u.TipoCuenta == CuentaTipo.Tienda, ct);

    /// <summary>Lanza 403 si alguno de los usuarios es una cuenta de tienda.</summary>
    public static async Task ExigirJugadoresAsync(this IAppDbContext db, CancellationToken ct, params Guid[] usuarios)
    {
        var ids = usuarios.Distinct().ToList();
        if (await db.Usuarios.AnyAsync(u => ids.Contains(u.Id) && u.TipoCuenta == CuentaTipo.Tienda, ct)) throw NegocioException.Prohibido(Mensaje);
    }
}
