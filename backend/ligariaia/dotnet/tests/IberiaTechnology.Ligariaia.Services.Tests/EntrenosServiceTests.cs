using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Calendario;
using IberiaTechnology.Ligariaia.Services.Application.Entrenos;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Ligas;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class EntrenosServiceTests
{
    private static readonly string[] Roles = ["ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "JUGADOR", "TUTOR"];

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public EntrenosService Svc = null!;
        public EscuelaService Esc = null!;
        public LigasService Ligas = null!;
        public CalendarioService Cal = null!;
        public Guid Ayto, EscA, EscB, AdminAyto, AdminA, AdminB, Entrenador, Madre, Ajeno, JugadorUsuario;
        public Guid EquipoA, EquipoB, Hijo, Mayor, Adulto;
        public short Rol(string c) => Db.Roles.Single(r => r.Codigo == c).Id;
    }

    private static Guid Org(Mundo m, string n, OrganizacionTipo t) { var o = new Organizacion { Id = Guid.NewGuid(), Nombre = n, Tipo = t }; m.Db.Organizaciones.Add(o); return o.Id; }
    private static Guid Usr(Mundo m, string mail) { var u = new Usuario { Id = Guid.NewGuid(), Email = mail }; m.Db.Usuarios.Add(u); return u.Id; }
    private static void Asig(Mundo m, Guid u, string rol, Guid org) =>
        m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Rol(rol), OrganizacionId = org });

    /// <summary>Dos escuelas con un equipo cada una, una liga de 2 equipos con calendario y un hijo (con madre) en el equipo A.</summary>
    private static async Task<(Mundo M, Guid Liga)> Crear(TimeProvider? reloj = null)
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new LigariaIaDbContext(o) };
        short id = 1;
        foreach (var c in Roles) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        m.Ayto = Org(m, "Ayuntamiento", OrganizacionTipo.Ayuntamiento); m.EscA = Org(m, "Escuela A", OrganizacionTipo.Escuela); m.EscB = Org(m, "Escuela B", OrganizacionTipo.Escuela);
        m.AdminAyto = Usr(m, "ayto@x.es"); m.AdminA = Usr(m, "a@x.es"); m.AdminB = Usr(m, "b@x.es"); m.Entrenador = Usr(m, "e@x.es");
        m.Madre = Usr(m, "madre@x.es"); m.Ajeno = Usr(m, "ajeno@x.es"); m.JugadorUsuario = Usr(m, "jug@x.es");
        m.Db.SaveChanges();
        Asig(m, m.AdminAyto, "ORGANIZADOR_LIGAS", m.Ayto); Asig(m, m.AdminA, "ADMIN_ESCUELAS", m.EscA); Asig(m, m.AdminB, "ADMIN_ESCUELAS", m.EscB);
        Asig(m, m.Entrenador, "ENTRENADOR", m.EscA);
        m.Db.SaveChanges();
        var acceso = new Acceso(m.Db);
        var tp = reloj ?? TimeProvider.System;
        m.Ligas = new LigasService(m.Db, acceso, tp); m.Esc = new EscuelaService(m.Db, acceso, tp);
        var clasif = new Clasificador(m.Db);
        m.Cal = new CalendarioService(m.Db, m.Ligas, clasif);
        m.Svc = new EntrenosService(m.Db, acceso, tp);

        m.EquipoA = (await m.Esc.CrearEquipoAsync(m.AdminA, m.EscA, new("Alevín A", "TENIS", null), default)).Id;
        m.EquipoB = (await m.Esc.CrearEquipoAsync(m.AdminB, m.EscB, new("Alevín B", "TENIS", null), default)).Id;
        await m.Esc.AsignarEntrenadorAsync(m.AdminA, m.EquipoA, m.Entrenador, default);
        m.Hijo = (await m.Esc.CrearJugadorAsync(m.AdminA, m.EscA, new("Pablo", "García", new DateOnly(2016, 5, 5)), default)).Id;
        m.Mayor = (await m.Esc.CrearJugadorAsync(m.AdminA, m.EscA, new("Ana", "Ruiz", new DateOnly(2000, 1, 1)), default)).Id;
        m.Adulto = m.Mayor;
        foreach (var j in new[] { m.Hijo, m.Mayor }) await m.Esc.AnadirJugadorAsync(m.AdminA, m.EquipoA, j, default);
        var rival = (await m.Esc.CrearJugadorAsync(m.AdminB, m.EscB, new("Rival", "Uno", new DateOnly(2016, 1, 1)), default)).Id;
        await m.Esc.AnadirJugadorAsync(m.AdminB, m.EquipoB, rival, default);
        m.Db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = m.Madre, JugadorId = m.Hijo });
        (await m.Db.Jugadores.FindAsync(m.Mayor))!.UsuarioId = m.JugadorUsuario;
        await m.Db.SaveChangesAsync();

        var liga = await m.Ligas.CrearLigaAsync(m.AdminAyto, m.Ayto, new("Liga", "TENIS", "MUNICIPAL", null, null, "PUBLICA", null, null, null, "LIGA", 6, 3, false, null), default);
        await m.Ligas.PublicarAsync(m.AdminAyto, liga, default);
        await m.Ligas.InscribirAsync(m.AdminA, liga, new(m.EquipoA, null), default);
        await m.Ligas.InscribirAsync(m.AdminB, liga, new(m.EquipoB, null), default);
        foreach (var i in await m.Db.Inscripciones.ToListAsync()) i.Estado = InscripcionEstado.Aceptada;
        await m.Db.SaveChangesAsync();
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        return (m, liga);
    }

    private static Guid Partido(Mundo m) => m.Db.Encuentros.Single().Id;

    // ───────── Entrenos ─────────
    [Fact]
    public async Task Entrenador_y_admin_de_la_escuela_asignan_entrenos_pero_no_un_ajeno()
    {
        var (m, _) = await Crear();
        var f = new DateTimeOffset(2027, 4, 1, 17, 0, 0, TimeSpan.Zero);
        await m.Svc.CrearEntrenoAsync(m.Entrenador, new(m.EquipoA, f, 60, " Pista 2 ", null), default);
        await m.Svc.CrearEntrenoAsync(m.AdminA, new(m.EquipoA, f.AddDays(1), null, null, "Físico"), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearEntrenoAsync(m.Ajeno, new(m.EquipoA, f, null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearEntrenoAsync(m.AdminB, new(m.EquipoA, f, null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearEntrenoAsync(m.Entrenador, new(m.EquipoA, f, 4, null, null), default)); // duración fuera de rango
        var l = await m.Svc.MisEntrenosAsync(m.Entrenador, default);
        Assert.Equal(2, l.Count);
        Assert.Equal("Pista 2", l[0].Lugar);
        Assert.True(l[0].Fecha < l[1].Fecha);
    }

    [Fact]
    public async Task Ven_los_entrenos_el_equipo_sus_familias_y_la_escuela_pero_no_otros()
    {
        var (m, _) = await Crear();
        await m.Svc.CrearEntrenoAsync(m.Entrenador, new(m.EquipoA, DateTimeOffset.UtcNow.AddDays(3), null, null, null), default);
        Assert.Single(await m.Svc.MisEntrenosAsync(m.Madre, default));          // tutora de un jugador del equipo
        Assert.Single(await m.Svc.MisEntrenosAsync(m.JugadorUsuario, default)); // jugadora con cuenta
        Assert.Single(await m.Svc.MisEntrenosAsync(m.AdminA, default));
        Assert.Empty(await m.Svc.MisEntrenosAsync(m.Ajeno, default));
        Assert.Empty(await m.Svc.MisEntrenosAsync(m.AdminB, default));
    }

    [Fact]
    public async Task Cambiar_de_equipo_exige_gestionar_ambos_y_borrar_exige_permiso()
    {
        var (m, _) = await Crear();
        var f = DateTimeOffset.UtcNow.AddDays(2);
        var id = await m.Svc.CrearEntrenoAsync(m.Entrenador, new(m.EquipoA, f, null, null, null), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarEntrenoAsync(m.Entrenador, id, new(m.EquipoB, f, null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarEntrenoAsync(m.Madre, id, new(m.EquipoA, f, null, null, null), default));
        await m.Svc.ActualizarEntrenoAsync(m.AdminA, id, new(m.EquipoA, f.AddHours(1), 90, "Club", "x"), default);
        Assert.Equal(90, (await m.Svc.MisEntrenosAsync(m.AdminA, default)).Single().DuracionMin);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarEntrenoAsync(m.Madre, id, default));
        await m.Svc.EliminarEntrenoAsync(m.Entrenador, id, default);
        Assert.Empty(await m.Svc.MisEntrenosAsync(m.AdminA, default));
    }

    // ───────── Convocatorias ─────────
    [Fact]
    public async Task El_entrenador_convoca_y_la_familia_responde()
    {
        var (m, _) = await Crear();
        var p = Partido(m);
        await m.Svc.ConvocarAsync(m.Entrenador, p, new(m.EquipoA, [m.Hijo]), default);
        var vista = await m.Svc.ConvocatoriasAsync(m.Madre, null, default); // a las que puede responder
        var c = Assert.Single(vista);
        Assert.Equal(("Pablo G.", true, true, true, false), (c.NombreMostrado, c.Convocado, c.EsMio, c.PuedeResponder, c.Gestiona));
        Assert.Null(c.Asiste);
        await m.Svc.ResponderAsync(m.Madre, p, new(m.Hijo, true), default);
        Assert.True(Assert.Single(await m.Svc.ConvocatoriasAsync(m.Madre, p, default)).Asiste);
        // El entrenador ve a todo su equipo con las respuestas; los del rival no aparecen.
        var todos = await m.Svc.ConvocatoriasAsync(m.Entrenador, p, default);
        Assert.Equal(2, todos.Count);
        Assert.All(todos, x => { Assert.Equal(m.EquipoA, x.EquipoId); Assert.True(x.Gestiona); });
        // Convocar de nuevo con otra lista quita a los que no estén.
        await m.Svc.ConvocarAsync(m.AdminA, p, new(m.EquipoA, [m.Mayor]), default);
        Assert.False((await m.Svc.ConvocatoriasAsync(m.Entrenador, p, default)).Single(x => x.JugadorId == m.Hijo).Convocado);
        Assert.True((await m.Svc.ConvocatoriasAsync(m.Entrenador, p, default)).Single(x => x.JugadorId == m.Mayor).Convocado);
    }

    [Fact]
    public async Task A_un_menor_solo_le_responde_su_tutor_y_a_un_mayor_el_mismo()
    {
        var (m, _) = await Crear();
        var p = Partido(m);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ResponderAsync(m.Ajeno, p, new(m.Hijo, true), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ResponderAsync(m.Entrenador, p, new(m.Hijo, true), default));
        await m.Svc.ResponderAsync(m.JugadorUsuario, p, new(m.Mayor, false), default); // mayor de edad con cuenta
        Assert.False((await m.Svc.ConvocatoriasAsync(m.JugadorUsuario, p, default)).Single().Asiste);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ResponderAsync(m.JugadorUsuario, p, new(m.Hijo, true), default));
    }

    [Fact]
    public async Task Solo_el_equipo_del_entrenador_puede_convocarse_y_con_jugadores_del_equipo()
    {
        var (m, _) = await Crear();
        var p = Partido(m);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ConvocarAsync(m.Madre, p, new(m.EquipoA, [m.Hijo]), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ConvocarAsync(m.AdminB, p, new(m.EquipoA, [m.Hijo]), default));
        var rival = (await m.Db.EquiposMiembros.FirstAsync(x => x.EquipoId == m.EquipoB)).JugadorId;
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ConvocarAsync(m.Entrenador, p, new(m.EquipoA, [rival]), default));
    }

    [Fact]
    public async Task Un_partido_jugado_o_pasado_ya_no_admite_convocatoria_ni_respuestas()
    {
        var (m, _) = await Crear();
        var p = Partido(m);
        var en = await m.Db.Encuentros.SingleAsync(); en.FechaHora = DateTimeOffset.UtcNow.AddDays(-1); await m.Db.SaveChangesAsync();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ConvocarAsync(m.Entrenador, p, new(m.EquipoA, [m.Hijo]), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ResponderAsync(m.Madre, p, new(m.Hijo, true), default));
        Assert.Empty(await m.Svc.ConvocatoriasAsync(m.Entrenador, null, default));
        en.FechaHora = null; en.Estado = EncuentroEstado.Suspendido; await m.Db.SaveChangesAsync();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ConvocarAsync(m.Entrenador, p, new(m.EquipoA, [m.Hijo]), default));
    }
}
