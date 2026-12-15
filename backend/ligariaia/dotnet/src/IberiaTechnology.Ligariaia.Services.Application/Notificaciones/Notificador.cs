using System.Text.Json;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Notificaciones;

/// <summary>
/// Crea avisos en la bandeja de los usuarios (sustituye a <c>app.notificar</c> y a los disparadores de Supabase).
/// Los avisos se añaden al contexto: los guarda el <c>SaveChanges</c> del servicio que los provoca, en la misma transacción.
/// </summary>
public sealed class Notificador(IAppDbContext db, TimeProvider clock)
{
    public static class Tipos
    {
        public const string Resultado = "resultado_registrado", CompeticionEnCurso = "competicion_en_curso", Inscripcion = "inscripcion_estado",
            Programacion = "partido_programacion", Entreno = "entreno", Convocatoria = "convocatoria";
    }

    private static readonly TimeZoneInfo Madrid = Zona();
    private static TimeZoneInfo Zona()
    {
        foreach (var id in new[] { "Europe/Madrid", "Romance Standard Time" })
            try { return TimeZoneInfo.FindSystemTimeZoneById(id); } catch (TimeZoneNotFoundException) { } catch (InvalidTimeZoneException) { }
        return TimeZoneInfo.Utc;
    }

    /// <summary>«12/03/2026 a las 18:00», en hora de Madrid.</summary>
    public static string Cuando(DateTimeOffset f) =>
        TimeZoneInfo.ConvertTime(f, Madrid).ToString("dd/MM/yyyy 'a las' HH:mm", System.Globalization.CultureInfo.InvariantCulture);

    /// <summary>
    /// Avisa a un usuario respetando sus preferencias: app desactivada = ya leído (no aparece en la bandeja);
    /// email desactivado = 'OMITIDO'; ambos desactivados = no se crea. Nunca se avisa al autor del evento.
    /// </summary>
    public async Task AvisarAsync(Guid? destino, string tipo, string titulo, string cuerpo, IReadOnlyDictionary<string, object?> datos, Guid? autor, CancellationToken ct)
    {
        if (destino is not { } u || u == autor) return;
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

    /// <summary>Cuentas ligadas a un equipo: jugadores con cuenta, tutores y entrenadores.</summary>
    public async Task<List<Guid>> DestinatariosEquipoAsync(Guid equipo, CancellationToken ct)
    {
        var jugadores = await db.EquiposMiembros.Where(m => m.EquipoId == equipo && m.Jugador.UsuarioId != null).Select(m => m.Jugador.UsuarioId!.Value).ToListAsync(ct);
        var tutores = await db.EquiposMiembros.Where(m => m.EquipoId == equipo).SelectMany(m => db.TutoresJugador.Where(t => t.JugadorId == m.JugadorId).Select(t => t.TutorUsuarioId)).ToListAsync(ct);
        var entrenadores = await db.EntrenadoresEquipo.Where(e => e.EquipoId == equipo).Select(e => e.UsuarioId).ToListAsync(ct);
        return jugadores.Concat(tutores).Concat(entrenadores).Distinct().ToList();
    }

    /// <summary>Avisa a todas las cuentas de varios equipos (sin repetir).</summary>
    public async Task AvisarEquiposAsync(IEnumerable<Guid> equipos, string tipo, string titulo, string cuerpo, IReadOnlyDictionary<string, object?> datos, Guid? autor, CancellationToken ct)
    {
        var destinos = new HashSet<Guid>();
        foreach (var e in equipos.Distinct()) foreach (var d in await DestinatariosEquipoAsync(e, ct)) destinos.Add(d);
        foreach (var d in destinos) await AvisarAsync(d, tipo, titulo, cuerpo, datos, autor, ct);
    }

    /// <summary>Calendario generado (o liga reabierta): la competición pasa a EN_CURSO y se avisa a los equipos inscritos.</summary>
    public async Task CompeticionEnCursoAsync(Competicion c, Guid? autor, CancellationToken ct)
    {
        var equipos = await db.Inscripciones.Where(i => i.Categoria.CompeticionId == c.Id && i.Estado == Domain.Enums.InscripcionEstado.Aceptada).Select(i => i.EquipoId).ToListAsync(ct);
        await AvisarEquiposAsync(equipos, Tipos.CompeticionEnCurso, "Calendario disponible",
            $"La competición «{c.Nombre}» ya está en marcha. Consulta tus encuentros.",
            new Dictionary<string, object?> { ["ruta"] = "competicion", ["competicion_id"] = c.Id }, autor, ct);
    }
}
