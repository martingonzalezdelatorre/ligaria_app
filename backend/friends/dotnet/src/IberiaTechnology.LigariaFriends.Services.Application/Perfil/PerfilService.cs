using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Perfil;

/// <summary>Datos y ajustes de la cuenta del jugador (columnas editables de <c>perfil</c>).</summary>
public sealed class PerfilService(IAppDbContext db)
{
    private static string? Limpia(string? s, int max, string campo)
    {
        var t = s?.Trim();
        if (string.IsNullOrEmpty(t)) return null;
        if (t.Length > max) throw NegocioException.Invalido($"{campo} es demasiado largo (máximo {max}).");
        return t;
    }

    private async Task<Usuario> UsuarioAsync(Guid uid, CancellationToken ct) =>
        await db.Usuarios.FirstOrDefaultAsync(u => u.Id == uid && u.Activo, ct) ?? throw NegocioException.NoEncontrado("Usuario no encontrado.");

    public async Task<AjustesDto> AjustesAsync(Guid uid, CancellationToken ct)
    {
        var u = await UsuarioAsync(uid, ct);
        return new(u.Email, u.Nombre ?? "", u.Apellidos ?? "", u.Localidad ?? "", u.Provincia ?? "", u.Telefono ?? "",
            u.RankingGlobal, u.RankingProvincia, u.RankingLocalidad, u.Notificaciones, u.Buscable, u.TelefonoVisible);
    }

    public async Task GuardarDatosAsync(Guid uid, GuardarDatosRequest r, CancellationToken ct)
    {
        var u = await UsuarioAsync(uid, ct);
        var tel = Limpia(r.Telefono, 20, "El teléfono");
        if (tel is { Length: < 6 }) throw NegocioException.Invalido("El teléfono debe tener entre 6 y 20 caracteres.");
        u.Nombre = Limpia(r.Nombre, 120, "El nombre");
        u.Apellidos = Limpia(r.Apellidos, 80, "Los apellidos");
        u.Localidad = Limpia(r.Localidad, 80, "La localidad");
        u.Provincia = Limpia(r.Provincia, 80, "La provincia");
        u.Telefono = tel;
        await db.SaveChangesAsync(ct);
    }

    public async Task EstablecerAsync(Guid uid, PreferenciaRequest r, CancellationToken ct)
    {
        var u = await UsuarioAsync(uid, ct);
        switch ((r.Preferencia ?? "").Trim().ToLowerInvariant())
        {
            case "ranking_global": u.RankingGlobal = r.Valor; break;
            case "ranking_provincia": u.RankingProvincia = r.Valor; break;
            case "ranking_localidad": u.RankingLocalidad = r.Valor; break;
            case "notificaciones": u.Notificaciones = r.Valor; break;
            case "buscable": u.Buscable = r.Valor; break;
            case "telefono_visible": u.TelefonoVisible = r.Valor; break;
            default: throw NegocioException.Invalido("Preferencia no válida.");
        }
        await db.SaveChangesAsync(ct);
    }
}
