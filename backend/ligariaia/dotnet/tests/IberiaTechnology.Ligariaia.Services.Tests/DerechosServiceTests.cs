using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Derechos;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class DerechosServiceTests
{
    private static readonly string[] Roles = ["ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "JUGADOR", "TUTOR"];

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public DerechosService Svc = null!;
        public CuentaService Cuenta = null!;
        public EscuelaService Esc = null!;
        public Guid EscA, EscB, AdminA, AdminB, Madre, Ajeno, Hijo, HijoGrande, Equipo;
        public short Rol(string c) => Db.Roles.Single(r => r.Codigo == c).Id;
    }

    private static Guid Org(Mundo m, string n) { var o = new Organizacion { Id = Guid.NewGuid(), Nombre = n, Tipo = OrganizacionTipo.Escuela }; m.Db.Organizaciones.Add(o); return o.Id; }
    private static Guid Usr(Mundo m, string mail) { var u = new Usuario { Id = Guid.NewGuid(), Email = mail, Nombre = "Nombre " + mail }; m.Db.Usuarios.Add(u); return u.Id; }
    private static void Asig(Mundo m, Guid u, string rol, Guid org) =>
        m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Rol(rol), OrganizacionId = org });

    /// <summary>Escuela A con una madre y su hijo (2016) en un equipo; un hijo de 17 años sin equipo; otra escuela y un ajeno.</summary>
    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new LigariaIaDbContext(o) };
        short id = 1;
        foreach (var c in Roles) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        m.EscA = Org(m, "Escuela A"); m.EscB = Org(m, "Escuela B");
        m.AdminA = Usr(m, "a@x.es"); m.AdminB = Usr(m, "b@x.es"); m.Madre = Usr(m, "madre@x.es"); m.Ajeno = Usr(m, "ajeno@x.es");
        m.Db.SaveChanges();
        Asig(m, m.AdminA, "ADMIN_ESCUELAS", m.EscA); Asig(m, m.AdminB, "ADMIN_ESCUELAS", m.EscB); Asig(m, m.Madre, "TUTOR", m.EscA);
        m.Db.SaveChanges();
        var acceso = new Acceso(m.Db);
        m.Svc = new DerechosService(m.Db, acceso, TimeProvider.System);
        m.Cuenta = new CuentaService(m.Db, acceso);
        m.Esc = new EscuelaService(m.Db, acceso, TimeProvider.System);
        m.Hijo = (await m.Esc.CrearJugadorAsync(m.AdminA, m.EscA, new("Pablo", "García", new DateOnly(2016, 4, 4)), default)).Id;
        m.HijoGrande = (await m.Esc.CrearJugadorAsync(m.AdminA, m.EscA, new("Luis", "García", DateOnly.FromDateTime(DateTime.UtcNow).AddYears(-17)), default)).Id;
        m.Db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = m.Madre, JugadorId = m.Hijo });
        m.Db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = m.Madre, JugadorId = m.HijoGrande });
        m.Equipo = (await m.Esc.CrearEquipoAsync(m.AdminA, m.EscA, new("Alevín", "TENIS", null), default)).Id;
        await m.Db.SaveChangesAsync();
        await m.Esc.AnadirJugadorAsync(m.AdminA, m.Equipo, m.Hijo, default);
        return m;
    }

    // ───────── Consentimiento ─────────
    [Fact]
    public async Task El_tutor_da_y_retira_el_consentimiento_y_la_escuela_lo_ve()
    {
        var m = await Crear();
        var antes = await m.Svc.ConsentimientosAsync(m.Madre, null, default);
        Assert.Equal(2, antes.Count);
        Assert.All(antes, c => Assert.Equal("pendiente", c.Estado));
        Assert.True(antes.Single(c => c.JugadorId == m.Hijo).Requerido);        // 9-10 años: menor de 14
        Assert.False(antes.Single(c => c.JugadorId == m.HijoGrande).Requerido); // 17: menor de edad pero no de 14
        await m.Svc.DarConsentimientoAsync(m.Madre, m.Hijo, default);
        Assert.Equal("otorgado", (await m.Svc.ConsentimientosAsync(m.AdminA, m.EscA, default)).Single(c => c.JugadorId == m.Hijo).Estado);
        await m.Svc.RetirarConsentimientoAsync(m.Madre, m.Hijo, default);
        var r = (await m.Svc.ConsentimientosAsync(m.Madre, null, default)).Single(c => c.JugadorId == m.Hijo);
        Assert.Equal("retirado", r.Estado); Assert.NotNull(r.RetiradoEn);
        await m.Svc.DarConsentimientoAsync(m.Madre, m.Hijo, default); // se puede volver a dar
        Assert.Equal("otorgado", (await m.Svc.ConsentimientosAsync(m.Madre, null, default)).Single(c => c.JugadorId == m.Hijo).Estado);
    }

    [Fact]
    public async Task El_consentimiento_registra_la_version_del_texto_y_muestra_al_responsable()
    {
        var m = await Crear();
        var esc = await m.Db.Organizaciones.SingleAsync(o => o.Id == m.EscA);
        esc.Cif = "G12345678"; esc.Direccion = "Calle Mayor 1"; esc.Ciudad = "Madrid"; esc.EmailContacto = "info@escuela-a.es";
        await m.Db.SaveChangesAsync();

        var antes = (await m.Svc.ConsentimientosAsync(m.Madre, null, default)).Single(c => c.JugadorId == m.Hijo);
        Assert.Null(antes.VersionTexto);                       // aún no consta ninguna versión aceptada
        Assert.Equal("Escuela A", antes.EscuelaNombre);
        Assert.Equal("G12345678", antes.EscuelaCif);
        Assert.Equal("Calle Mayor 1, Madrid", antes.EscuelaDireccion);
        Assert.Equal("info@escuela-a.es", antes.EscuelaEmail);
        Assert.True(antes.SoyTutor);
        // El administrador de la escuela ve al menor, pero no es su tutor: no se le pide consentimiento.
        Assert.All(await m.Svc.ConsentimientosAsync(m.AdminA, m.EscA, default), c => Assert.False(c.SoyTutor));

        await m.Svc.DarConsentimientoAsync(m.Madre, m.Hijo, default);
        var despues = (await m.Svc.ConsentimientosAsync(m.Madre, null, default)).Single(c => c.JugadorId == m.Hijo);
        Assert.Equal(ConsentimientoTexto.Version, despues.VersionTexto);
    }

    [Fact]
    public async Task Solo_el_tutor_firma_y_solo_la_escuela_o_la_familia_ven_a_los_menores()
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.DarConsentimientoAsync(m.AdminA, m.Hijo, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.DarConsentimientoAsync(m.Ajeno, m.Hijo, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RetirarConsentimientoAsync(m.AdminA, m.Hijo, default));
        Assert.Empty(await m.Svc.ConsentimientosAsync(m.Ajeno, null, default));
        Assert.Empty(await m.Svc.ConsentimientosAsync(m.AdminB, null, default));
        Assert.Equal(2, (await m.Svc.ConsentimientosAsync(m.AdminA, m.EscA, default)).Count);
        var mayor = (await m.Esc.CrearJugadorAsync(m.AdminA, m.EscA, new("Ana", null, new DateOnly(2000, 1, 1)), default)).Id;
        m.Db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = m.Madre, JugadorId = mayor }); await m.Db.SaveChangesAsync();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.DarConsentimientoAsync(m.Madre, mayor, default)); // mayor de edad
    }

    // ───────── Acceso y portabilidad ─────────
    [Fact]
    public async Task Exportar_incluye_mi_cuenta_mis_roles_y_a_mis_hijos()
    {
        var m = await Crear();
        await m.Svc.DarConsentimientoAsync(m.Madre, m.Hijo, default);
        var d = await m.Svc.ExportarAsync(m.Madre, null, default);
        var cuenta = (Dictionary<string, object?>)d["cuenta"]!;
        Assert.Equal("madre@x.es", cuenta["email"]);
        Assert.Single((List<Dictionary<string, object?>>)d["roles"]!);
        var hijos = (List<Dictionary<string, object?>>)d["hijos"]!;
        Assert.Equal(2, hijos.Count);
        var pablo = hijos.Single(h => ((Dictionary<string, object?>)h["ficha"]!)["nombre"]!.ToString() == "Pablo");
        Assert.Equal("Escuela A", pablo["organizacion"]);
        Assert.Single((List<Dictionary<string, object?>>)pablo["equipos"]!);
        Assert.NotNull(pablo["consentimiento_tutor"]);
        Assert.Null(d["mi_ficha"]);
    }

    [Fact]
    public async Task Exportar_una_ficha_exige_ser_el_jugador_su_tutor_o_su_escuela()
    {
        var m = await Crear();
        Assert.True((await m.Svc.ExportarAsync(m.Madre, m.Hijo, default)).ContainsKey("jugador"));
        Assert.True((await m.Svc.ExportarAsync(m.AdminA, m.Hijo, default)).ContainsKey("jugador"));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ExportarAsync(m.AdminB, m.Hijo, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ExportarAsync(m.Ajeno, m.Hijo, default));
    }

    // ───────── Supresión ─────────
    [Fact]
    public async Task Una_ficha_sin_uso_se_borra_y_una_ya_usada_se_anonimiza_conservando_los_resultados()
    {
        var m = await Crear();
        await m.Svc.AnonimizarJugadorAsync(m.Madre, m.HijoGrande, default);
        Assert.Null(await m.Db.Jugadores.FindAsync(m.HijoGrande));
        // Hijo con partidos: se anonimiza.
        m.Db.PartidosJugadores.Add(new PartidoJugador { PartidoId = Guid.NewGuid(), JugadorId = m.Hijo, Lado = LadoTipo.Local });
        await m.Db.SaveChangesAsync();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnonimizarJugadorAsync(m.Ajeno, m.Hijo, default));
        await m.Svc.AnonimizarJugadorAsync(m.AdminA, m.Hijo, default);
        var j = (await m.Db.Jugadores.FindAsync(m.Hijo))!;
        Assert.Equal(("Jugador eliminado", null, null), (j.Nombre, j.Apellidos, j.FechaNacimiento));
        Assert.Empty(await m.Db.TutoresJugador.Where(t => t.JugadorId == m.Hijo).ToListAsync());
        Assert.Single(await m.Db.PartidosJugadores.ToListAsync());
    }

    [Fact]
    public async Task Eliminar_mi_cuenta_borra_al_usuario_y_a_los_hijos_sin_otro_tutor()
    {
        var m = await Crear();
        var padre = Usr(m, "padre@x.es"); await m.Db.SaveChangesAsync();
        m.Db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = padre, JugadorId = m.Hijo }); // Pablo tiene dos tutores: se conserva
        m.Db.Invitaciones.Add(new Invitacion { Id = Guid.NewGuid(), OrganizacionId = m.EscA, Email = "madre@x.es", RolId = m.Rol("TUTOR"), CaducaEn = DateTimeOffset.UtcNow.AddDays(5) });
        await m.Db.SaveChangesAsync();
        await m.Svc.EliminarMiCuentaAsync(m.Madre, default);
        Assert.Null(await m.Db.Usuarios.FindAsync(m.Madre));
        Assert.Empty(await m.Db.AsignacionesRol.Where(a => a.UsuarioId == m.Madre).ToListAsync());
        Assert.Null(await m.Db.Jugadores.FindAsync(m.HijoGrande));           // solo ella lo tutelaba
        Assert.NotNull(await m.Db.Jugadores.FindAsync(m.Hijo));              // el padre sigue
        Assert.Equal(padre, Assert.Single(await m.Db.TutoresJugador.Where(t => t.JugadorId == m.Hijo).ToListAsync()).TutorUsuarioId);
        Assert.Empty(await m.Db.Invitaciones.ToListAsync());
    }

    [Fact]
    public async Task No_se_borra_la_cuenta_si_organizas_ligas_o_eres_el_unico_administrador_o_eres_el_admin_de_la_plataforma()
    {
        var m = await Crear();
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarMiCuentaAsync(m.AdminA, default)); // único admin de la escuela A
        Assert.Equal("UNICO_ADMIN", e.Codigo);
        var otro = Usr(m, "otro@x.es"); await m.Db.SaveChangesAsync(); Asig(m, otro, "ADMIN_ESCUELAS", m.EscA); await m.Db.SaveChangesAsync();
        await m.Svc.EliminarMiCuentaAsync(m.AdminA, default); // ya hay otro administrador
        Assert.Null(await m.Db.Usuarios.FindAsync(m.AdminA));
        var org = Usr(m, "org@x.es"); await m.Db.SaveChangesAsync();
        m.Db.Competiciones.Add(new Competicion { Id = Guid.NewGuid(), OrganizacionId = m.EscB, OrganizadorId = org, Nombre = "L", Tipo = CompeticionTipo.Municipal, Deporte = DeporteTipo.Tenis });
        await m.Db.SaveChangesAsync();
        Assert.Equal("ORGANIZA_LIGAS", (await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarMiCuentaAsync(org, default))).Codigo);
        var admin = Usr(m, "root@x.es"); await m.Db.SaveChangesAsync(); Asig(m, admin, "ADMINISTRADOR", m.EscA); await m.Db.SaveChangesAsync();
        Assert.Equal("ADMIN_NO_ELIMINABLE", (await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarMiCuentaAsync(admin, default))).Codigo);
    }

    // ───────── Cuenta y organización ─────────
    [Fact]
    public async Task Perfil_se_lee_y_se_guarda_recortado()
    {
        var m = await Crear();
        await m.Cuenta.GuardarPerfilAsync(m.Madre, new("  Marta López ", " 600 "), default);
        Assert.Equal(new PerfilDto("Marta López", "600"), await m.Cuenta.PerfilAsync(m.Madre, default));
        await m.Cuenta.GuardarPerfilAsync(m.Madre, new("Marta", "  "), default);
        Assert.Equal("", (await m.Cuenta.PerfilAsync(m.Madre, default)).Telefono);
    }

    [Fact]
    public async Task Los_datos_de_la_organizacion_los_ve_un_miembro_y_los_edita_su_administrador()
    {
        var m = await Crear();
        Assert.Equal("Escuela A", (await m.Cuenta.OrganizacionAsync(m.Madre, m.EscA, default)).Nombre);
        await Assert.ThrowsAsync<NegocioException>(() => m.Cuenta.OrganizacionAsync(m.Ajeno, m.EscA, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Cuenta.GuardarOrganizacionAsync(m.Madre, m.EscA, new("X", null, null, null, null, null, null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Cuenta.GuardarOrganizacionAsync(m.AdminB, m.EscA, new("X", null, null, null, null, null, null, null, null), default));
        await m.Cuenta.GuardarOrganizacionAsync(m.AdminA, m.EscA, new(" Club Norte ", "B123", "Madrid", "C/ Sol 1", "28001", "Madrid", "910", "hola@club.es", "https://club.es"), default);
        var o = await m.Cuenta.OrganizacionAsync(m.AdminA, m.EscA, default);
        Assert.Equal(("Club Norte", "B123", "28001", "https://club.es"), (o.Nombre, o.Cif, o.CodigoPostal, o.Web));
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.Cuenta.GuardarOrganizacionAsync(m.AdminA, m.EscA, new("escuela b", null, null, null, null, null, null, null, null), default));
        Assert.Equal(409, e.Status);
        await Assert.ThrowsAsync<NegocioException>(() => m.Cuenta.GuardarOrganizacionAsync(m.AdminA, m.EscA, new("  ", null, null, null, null, null, null, null, null), default));
    }
}
