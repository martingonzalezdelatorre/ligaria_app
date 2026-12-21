using System.Text.Json;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;

/// <summary>
/// Crea avisos en la bandeja de los usuarios (sustituye a <c>app.notificar</c> y a los disparadores de Supabase).
/// Los avisos se añaden al contexto: los guarda el <c>SaveChanges</c> del servicio que los provoca, en la misma transacción.
/// </summary>
public sealed class Notificador(IAppDbContext db, TimeProvider clock)
{
    /// <summary>Tipos de aviso; coinciden con los que la app muestra en sus preferencias.</summary>
    public static class Tipos
    {
        public const string ResultadoPorConfirmar = "resultado_por_confirmar", BorradoPartido = "borrado_partido", PedidoNuevo = "pedido_nuevo",
            PedidoCancelado = "pedido_cancelado", PedidoEstado = "pedido_estado", ReservaNueva = "reserva_nueva", ReservaCancelada = "reserva_cancelada", Mensaje = "mensaje";
    }

    private static readonly TimeZoneInfo Madrid = Zona();
    private static TimeZoneInfo Zona()
    {
        foreach (var id in new[] { "Europe/Madrid", "Romance Standard Time" })
            try { return TimeZoneInfo.FindSystemTimeZoneById(id); } catch (TimeZoneNotFoundException) { } catch (InvalidTimeZoneException) { }
        return TimeZoneInfo.Utc;
    }

    /// <summary>«12/03 18:00», en hora de Madrid.</summary>
    public static string Cuando(DateTimeOffset f) => TimeZoneInfo.ConvertTime(f, Madrid).ToString("dd/MM HH:mm", System.Globalization.CultureInfo.InvariantCulture);

    /// <summary>Apodo, o nombre, o «Jugador».</summary>
    public async Task<string> NombreAsync(Guid usuario, CancellationToken ct)
    {
        var u = await db.Usuarios.AsNoTracking().Where(x => x.Id == usuario).Select(x => new { x.Apodo, x.Nombre }).FirstOrDefaultAsync(ct);
        return !string.IsNullOrWhiteSpace(u?.Apodo) ? u!.Apodo!.Trim() : !string.IsNullOrWhiteSpace(u?.Nombre) ? u!.Nombre!.Trim() : "Jugador";
    }

    /// <summary>
    /// Avisa a un usuario respetando el interruptor general de su perfil y sus preferencias por tipo: app desactivada = ya leído
    /// (no aparece en la bandeja); email desactivado = 'OMITIDO'; ambos desactivados = no se crea. Nunca se avisa al autor del evento.
    /// </summary>
    public async Task AvisarAsync(Guid? destino, string tipo, string titulo, string cuerpo, IReadOnlyDictionary<string, object?> datos, Guid? autor, CancellationToken ct)
    {
        if (destino is not { } u || u == autor) return;
        var perfil = await db.Usuarios.AsNoTracking().Where(x => x.Id == u).Select(x => new { x.Notificaciones }).FirstOrDefaultAsync(ct);
        if (perfil is null || !perfil.Notificaciones) return;
        var pref = await db.NotificacionesPreferencias.AsNoTracking().FirstOrDefaultAsync(p => p.UsuarioId == u && p.Tipo == tipo, ct);
        bool app = pref?.App ?? true, email = pref?.Email ?? true;
        if (!app && !email) return;
        var ahora = clock.GetUtcNow();
        db.Notificaciones.Add(new Notificacion
        {
            Id = Guid.NewGuid(), UsuarioId = u, Tipo = tipo, Titulo = titulo, Cuerpo = cuerpo ?? "", Datos = JsonSerializer.Serialize(datos), CreatedAt = ahora,
            EmailEstado = email ? Notificacion.EmailPendiente : Notificacion.EmailOmitido, LeidaAt = app ? null : ahora,
        });
    }

    public async Task AvisarAAsync(IEnumerable<Guid> destinos, string tipo, string titulo, string cuerpo, IReadOnlyDictionary<string, object?> datos, Guid? autor, CancellationToken ct)
    {
        foreach (var d in destinos.Distinct()) await AvisarAsync(d, tipo, titulo, cuerpo, datos, autor, ct);
    }

    /// <summary>Jugadores de los dos participantes de un partido de liga.</summary>
    public async Task<List<Guid>> JugadoresDePartidoAsync(Partido p, CancellationToken ct) =>
        await db.ParticipantesJugadores.Where(j => j.ParticipanteId == p.LocalId || j.ParticipanteId == p.VisitanteId).Select(j => j.UsuarioId).Distinct().ToListAsync(ct);
}
