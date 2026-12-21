using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Admin;
using IberiaTechnology.Ligariaia.Services.Application.Auth;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Suscripciones;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Security;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Tests;

/// <summary>Planes, prueba de 30 días, solo lectura al caducar, cupo de fundadores y registro manual de pagos.</summary>
public class SuscripcionTests
{
    private sealed class Reloj(DateTimeOffset inicial) : TimeProvider
    {
        public DateTimeOffset Ahora { get; set; } = inicial;
        public override DateTimeOffset GetUtcNow() => Ahora;
    }
    private sealed class FakeToken : ITokenService
    {
        public AccessToken Create(Usuario usuario, IEnumerable<string> roles) => new("jwt", DateTimeOffset.UtcNow.AddHours(1));
    }
    private sealed class FakeReset : IPasswordResetNotifier
    {
        public Task EnviarAsync(Usuario usuario, string token, CancellationToken ct) => Task.CompletedTask;
    }

    private static readonly DateTimeOffset Hoy = new(2026, 12, 21, 10, 0, 0, TimeSpan.Zero);

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public Reloj Reloj = new(Hoy);
        public SuscripcionService Svc = null!;
        public Guid Admin, Ana, Beto, Sofia;     // Ana: admin de Escuela A; Beto: entrenador de A y de B; Sofia: sin organización
        public Guid OrgA, OrgB;
        public Organizacion A => Db.Organizaciones.Find(OrgA)!;
        public Organizacion B => Db.Organizaciones.Find(OrgB)!;
    }

    private static Mundo Crear()
    {
        var m = new Mundo
        {
            Db = new LigariaIaDbContext(new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options),
        };
        short id = 1;
        foreach (var c in new[] { "ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "TUTOR", "JUGADOR" }) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        var a = new Organizacion { Id = Guid.NewGuid(), Nombre = "Escuela A", Tipo = OrganizacionTipo.Escuela, Plan = PlanTipo.Prueba, PruebaHasta = Hoy.AddDays(10) };
        var b = new Organizacion { Id = Guid.NewGuid(), Nombre = "Escuela B", Tipo = OrganizacionTipo.Escuela, Plan = PlanTipo.Prueba, PruebaHasta = Hoy.AddDays(10) };
        m.Db.Organizaciones.AddRange(a, b);
        var admin = new Usuario { Id = Guid.NewGuid(), Email = "root@x.es" };
        var ana = new Usuario { Id = Guid.NewGuid(), Email = "ana@x.es" };
        var beto = new Usuario { Id = Guid.NewGuid(), Email = "beto@x.es" };
        var sofia = new Usuario { Id = Guid.NewGuid(), Email = "sofia@x.es" };
        m.Db.Usuarios.AddRange(admin, ana, beto, sofia);
        m.Db.SaveChanges();
        void Asignar(Guid u, short rol, Guid? org) => m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = rol, OrganizacionId = org });
        Asignar(admin.Id, 1, null); Asignar(ana.Id, 2, a.Id); Asignar(beto.Id, 4, a.Id); Asignar(beto.Id, 4, b.Id);
        m.Db.SaveChanges();
        m.Admin = admin.Id; m.Ana = ana.Id; m.Beto = beto.Id; m.Sofia = sofia.Id; m.OrgA = a.Id; m.OrgB = b.Id;
        m.Svc = new SuscripcionService(m.Db, new Acceso(m.Db), m.Reloj);
        return m;
    }

    // ───────── Estado ─────────

    [Fact]
    public void El_estado_sale_del_plan_y_de_las_fechas()
    {
        var o = new Organizacion();
        Assert.Equal(EstadoSuscripcion.Exenta, Planes.Estado(o, Hoy));
        Assert.Null(Planes.DiasRestantes(o, Hoy));

        o.Plan = PlanTipo.Prueba; o.PruebaHasta = Hoy.AddDays(5);
        Assert.Equal(EstadoSuscripcion.Prueba, Planes.Estado(o, Hoy));
        Assert.Equal(5, Planes.DiasRestantes(o, Hoy));
        Assert.Equal(EstadoSuscripcion.Caducada, Planes.Estado(o, Hoy.AddDays(5)));   // el último instante ya cuenta como caducada
        Assert.Equal(0, Planes.DiasRestantes(o, Hoy.AddDays(9)));
        o.PruebaHasta = null;
        Assert.Equal(EstadoSuscripcion.Caducada, Planes.Estado(o, Hoy));               // una prueba sin fecha no es ilimitada

        foreach (var plan in new[] { PlanTipo.Mensual, PlanTipo.Anual, PlanTipo.Fundador })
        {
            o.Plan = plan; o.SuscripcionHasta = Hoy.AddDays(1);
            Assert.Equal(EstadoSuscripcion.Activa, Planes.Estado(o, Hoy));
            Assert.Equal(EstadoSuscripcion.Caducada, Planes.Estado(o, Hoy.AddDays(2)));
            o.SuscripcionHasta = null;
            Assert.Equal(EstadoSuscripcion.Caducada, Planes.Estado(o, Hoy));
        }
    }

    [Fact]
    public void Las_tarifas_son_las_de_la_web()
    {
        Assert.Equal(29.90m, Planes.Importe(PlanTipo.Mensual, 1));
        Assert.Equal(299m, Planes.Importe(PlanTipo.Anual, 12));
        Assert.Equal(19.90m, Planes.Importe(PlanTipo.Fundador, 1));
        Assert.Equal(59.80m, Planes.Importe(PlanTipo.Mensual, 2));
        Assert.Equal(30, Planes.DiasPrueba);
        Assert.Equal(10, Planes.CupoFundador);
    }

    // ───────── Altas con prueba ─────────

    [Fact]
    public async Task El_alta_de_una_escuela_en_la_web_empieza_con_30_dias_de_prueba()
    {
        var db = new LigariaIaDbContext(new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options);
        short id = 1;
        foreach (var c in new[] { "ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS" }) db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        db.SaveChanges();
        var reloj = new Reloj(Hoy);
        var auth = new AuthService(db, new Pbkdf2PasswordHasher(), new FakeToken(), new FakeReset(),
            new HmacInvitacionTokens(Options.Create(new JwtOptions { Key = "una-clave-de-prueba-de-al-menos-32-caracteres!!" })), reloj);

        await auth.RegistrarAsync(new RegistroRequest("nueva@x.es", "Contrasena-1234", "Nueva", null, "escuela", "Academia Nueva", null, null), default);

        var org = await db.Organizaciones.SingleAsync();
        Assert.Equal(PlanTipo.Prueba, org.Plan);
        Assert.Equal(Hoy.AddDays(30), org.PruebaHasta);
        Assert.Null(org.SuscripcionHasta);
        Assert.Equal(EstadoSuscripcion.Prueba, Planes.Estado(org, Hoy));
    }

    [Fact]
    public async Task Una_organizacion_creada_por_el_administrador_tambien_empieza_en_prueba()
    {
        var m = Crear();
        var admin = new AdminOrganizacionesService(m.Db, new Acceso(m.Db), m.Reloj);
        var id = await admin.CrearAsync(m.Admin, new("Ayto. Centro", "AYUNTAMIENTO", null), default);
        var o = await m.Db.Organizaciones.FindAsync(id);
        Assert.Equal((PlanTipo.Prueba, Hoy.AddDays(30)), (o!.Plan, o.PruebaHasta));
    }

    // ───────── Consulta del usuario ─────────

    [Fact]
    public async Task Cada_usuario_ve_solo_sus_organizaciones_y_si_las_gestiona()
    {
        var m = Crear();
        var ana = await m.Svc.MisSuscripcionesAsync(m.Ana, default);
        var a = Assert.Single(ana);
        Assert.Equal(("Escuela A", "PRUEBA", "PRUEBA", 10, true), (a.Organizacion, a.Plan, a.Estado, a.DiasRestantes, a.Gestiona));

        var beto = await m.Svc.MisSuscripcionesAsync(m.Beto, default);
        Assert.Equal(["Escuela A", "Escuela B"], beto.Select(x => x.Organizacion).ToList());
        Assert.All(beto, x => Assert.False(x.Gestiona));                                  // entrenador: ve el estado, pero no gestiona

        Assert.Empty(await m.Svc.MisSuscripcionesAsync(m.Sofia, default));
    }

    // ───────── Solo lectura ─────────

    [Fact]
    public async Task Con_la_prueba_vigente_se_puede_escribir_y_al_caducar_no()
    {
        var m = Crear();
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Ana, null, default));
        m.Reloj.Ahora = Hoy.AddDays(11);
        Assert.True(await m.Svc.EscrituraBloqueadaAsync(m.Ana, null, default));
        Assert.True(await m.Svc.EscrituraBloqueadaAsync(m.Ana, m.OrgA, default));
    }

    [Fact]
    public async Task Renovar_desbloquea_y_el_administrador_de_la_plataforma_nunca_se_bloquea()
    {
        var m = Crear();
        m.Reloj.Ahora = Hoy.AddDays(11);
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Admin, null, default));        // sin organización propia
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Admin, m.OrgA, default));
        await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", null, "transf. 001", null), default);
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Ana, m.OrgA, default));
    }

    [Fact]
    public async Task Si_la_peticion_indica_la_organizacion_solo_cuenta_esa()
    {
        var m = Crear();
        m.A.PruebaHasta = Hoy.AddDays(-1);                                                // A caducada, B vigente
        await m.Db.SaveChangesAsync();
        Assert.True(await m.Svc.EscrituraBloqueadaAsync(m.Beto, m.OrgA, default));
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Beto, m.OrgB, default));
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Beto, null, default));         // sin organización en la ruta: basta con que una esté activa
        Assert.True(await m.Svc.EscrituraBloqueadaAsync(m.Ana, null, default));           // Ana solo está en A
    }

    [Fact]
    public async Task Sin_organizacion_o_siendo_ajeno_a_la_organizacion_de_la_ruta_no_se_bloquea()
    {
        var m = Crear();
        m.Reloj.Ahora = Hoy.AddDays(11);
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Sofia, null, default));
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Sofia, m.OrgA, default));      // no es miembro: que decida la autorización normal
    }

    [Fact]
    public async Task Las_organizaciones_exentas_nunca_se_bloquean()
    {
        var m = Crear();
        m.A.Plan = PlanTipo.Exento; m.A.PruebaHasta = null;
        await m.Db.SaveChangesAsync();
        m.Reloj.Ahora = Hoy.AddYears(5);
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Ana, m.OrgA, default));
    }

    [Theory]
    [InlineData("POST", true)]
    [InlineData("put", true)]
    [InlineData("PATCH", true)]
    [InlineData("DELETE", true)]
    [InlineData("GET", false)]
    [InlineData("HEAD", false)]
    [InlineData("OPTIONS", false)]
    public void Solo_las_escrituras_se_bloquean(string metodo, bool escribe) => Assert.Equal(escribe, ReglasSuscripcion.Escribe(metodo));

    [Theory]
    [InlineData("/api/auth/login", true)]
    [InlineData("/api/auth/cambiar-password", true)]
    [InlineData("/api/notificaciones/leidas", true)]
    [InlineData("/api/mi-cuenta", true)]
    [InlineData("/api/mi-cuenta/", true)]
    [InlineData("/api/mi-perfil", true)]
    [InlineData("/api/jugadores/11111111-1111-1111-1111-111111111111/consentimiento", true)]
    [InlineData("/api/jugadores/11111111-1111-1111-1111-111111111111/datos", true)]
    [InlineData("/api/jugadores/11111111-1111-1111-1111-111111111111/textos-legales/22222222-2222-2222-2222-222222222222", true)]
    [InlineData("/api/publico/solicitudes-presentacion", true)]
    [InlineData("/api/admin/organizaciones/11111111-1111-1111-1111-111111111111/pagos", true)]
    [InlineData("/API/Auth/Login", true)]
    [InlineData("/api/organizaciones/11111111-1111-1111-1111-111111111111/jugadores-con-tutores", false)]
    [InlineData("/api/equipos", false)]
    [InlineData("/api/jugadores/11111111-1111-1111-1111-111111111111/tutores", false)]
    [InlineData("/api/authx/otra", false)]
    [InlineData("/api/mi-cuenta/otra", false)]
    public void Estas_rutas_no_se_bloquean_porque_protegen_derechos(string ruta, bool exenta) => Assert.Equal(exenta, ReglasSuscripcion.RutaExenta(ruta));

    [Fact]
    public void La_organizacion_se_lee_de_la_ruta()
    {
        var id = Guid.NewGuid();
        Assert.Equal(id, ReglasSuscripcion.OrganizacionDeRuta($"/api/organizaciones/{id}/invitaciones-familia"));
        Assert.Equal(id, ReglasSuscripcion.OrganizacionDeRuta($"/api/organizaciones/{id}"));
        Assert.Equal(id, ReglasSuscripcion.OrganizacionDeRuta($"/api/organizaciones/{id}/"));
        Assert.Null(ReglasSuscripcion.OrganizacionDeRuta("/api/organizaciones/no-es-un-guid-pero-tiene-36-caracteres-xx/equipos"));
        Assert.Null(ReglasSuscripcion.OrganizacionDeRuta("/api/equipos"));
    }

    // ───────── Administración de la plataforma ─────────

    [Fact]
    public async Task Solo_el_administrador_gestiona_suscripciones()
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ResumenAsync(m.Ana, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarAsync(m.Ana, m.OrgA, new("ANUAL", null, Hoy.AddYears(1), null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RegistrarPagoAsync(m.Ana, m.OrgA, new("MENSUAL", null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.PagosAsync(m.Ana, m.OrgA, default));
    }

    [Fact]
    public async Task El_resumen_lista_todas_las_organizaciones_con_su_estado()
    {
        var m = Crear();
        m.B.PruebaHasta = Hoy.AddDays(-3);
        await m.Db.SaveChangesAsync();
        var r = await m.Svc.ResumenAsync(m.Admin, default);
        Assert.Equal(10, r.CupoFundador);
        Assert.Equal(0, r.FundadoresUsados);
        Assert.Equal([("Escuela A", "PRUEBA", 10), ("Escuela B", "CADUCADA", 0)], r.Organizaciones.Select(x => (x.Nombre, x.Estado, x.DiasRestantes ?? -1)).ToList());
    }

    [Fact]
    public async Task Cambiar_el_plan_valida_los_datos()
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarAsync(m.Admin, m.OrgA, new("GRATIS", null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarAsync(m.Admin, Guid.NewGuid(), new("EXENTO", null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarAsync(m.Admin, m.OrgA, new("ANUAL", null, null, null), default));   // de pago sin fecha
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarAsync(m.Admin, m.OrgA, new("EXENTO", null, null, new string('x', 501)), default));

        await m.Svc.CambiarAsync(m.Admin, m.OrgA, new("ANUAL", null, Hoy.AddYears(1), "  pagado por transferencia "), default);
        Assert.Equal((PlanTipo.Anual, Hoy.AddYears(1), "pagado por transferencia"), (m.A.Plan, m.A.SuscripcionHasta, m.A.NotaFacturacion));

        await m.Svc.CambiarAsync(m.Admin, m.OrgA, new("PRUEBA", null, null, null), default);                                                 // otra prueba: 30 días desde hoy
        Assert.Equal((PlanTipo.Prueba, Hoy.AddDays(30)), (m.A.Plan, m.A.PruebaHasta));

        await m.Svc.CambiarAsync(m.Admin, m.OrgA, new("EXENTO", null, null, null), default);
        Assert.Equal(EstadoSuscripcion.Exenta, Planes.Estado(m.A, Hoy.AddYears(9)));
    }

    [Fact]
    public async Task Ampliar_la_prueba_a_una_organizacion_caducada_la_reactiva()
    {
        var m = Crear();
        m.Reloj.Ahora = Hoy.AddDays(40);
        Assert.True(await m.Svc.EscrituraBloqueadaAsync(m.Ana, null, default));
        await m.Svc.CambiarAsync(m.Admin, m.OrgA, new("PRUEBA", Hoy.AddDays(60), null, null), default);
        Assert.False(await m.Svc.EscrituraBloqueadaAsync(m.Ana, null, default));
    }

    // ───────── Pagos ─────────

    [Fact]
    public async Task El_primer_pago_cuenta_desde_hoy_y_usa_la_tarifa_del_plan()
    {
        var m = Crear();
        var p = await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", null, " factura 2026-001 ", null), default);
        Assert.Equal(("MENSUAL", 29.90m, Hoy, Hoy.AddMonths(1), "factura 2026-001"), (p.Plan, p.Importe, p.PeriodoDesde, p.PeriodoHasta, p.Referencia));
        Assert.Equal((PlanTipo.Mensual, Hoy.AddMonths(1)), (m.A.Plan, m.A.SuscripcionHasta));
        Assert.Equal(EstadoSuscripcion.Activa, Planes.Estado(m.A, Hoy));

        var anual = await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgB, new("ANUAL", null, null, null), default);
        Assert.Equal((299m, Hoy.AddMonths(12)), (anual.Importe, anual.PeriodoHasta));
    }

    [Fact]
    public async Task Un_pago_con_periodo_vigente_se_encadena_y_con_periodo_caducado_empieza_hoy()
    {
        var m = Crear();
        await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", null, null, null), default);
        m.Reloj.Ahora = Hoy.AddDays(10);
        var segundo = await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", null, null, 2), default);
        Assert.Equal((Hoy.AddMonths(1), Hoy.AddMonths(3), 59.80m), (segundo.PeriodoDesde, segundo.PeriodoHasta, segundo.Importe));  // sin perder los días ya pagados

        m.Reloj.Ahora = Hoy.AddYears(2);                                                    // el periodo pagado venció hace mucho
        var tercero = await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", 25m, null, null), default);
        Assert.Equal((Hoy.AddYears(2), 25m), (tercero.PeriodoDesde, tercero.Importe));      // importe a medida (descuento)
        Assert.Equal(3, (await m.Svc.PagosAsync(m.Admin, m.OrgA, default)).Count);
        Assert.Equal(tercero.Id, (await m.Svc.PagosAsync(m.Admin, m.OrgA, default))[0].Id);  // el más reciente primero
    }

    [Fact]
    public async Task Los_dias_de_prueba_que_sobran_no_se_suman_al_primer_pago()
    {
        var m = Crear();                                                                    // 10 días de prueba por delante
        var p = await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", null, null, null), default);
        Assert.Equal(Hoy, p.PeriodoDesde);
    }

    [Theory]
    [InlineData("PRUEBA", null)]
    [InlineData("EXENTO", null)]
    [InlineData("INVENTADO", null)]
    [InlineData("MENSUAL", 0)]
    [InlineData("MENSUAL", 25)]
    [InlineData("MENSUAL", -1)]
    public async Task Un_pago_con_datos_no_validos_se_rechaza_y_no_cambia_nada(string plan, int? meses)
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new(plan, null, null, meses), default));
        Assert.Empty(await m.Db.PagosSuscripcion.ToListAsync());
        Assert.Equal(PlanTipo.Prueba, m.A.Plan);
    }

    [Fact]
    public async Task El_importe_y_la_referencia_tienen_limites()
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", -5m, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", 100001m, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("MENSUAL", null, new string('r', 121), null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RegistrarPagoAsync(m.Admin, Guid.NewGuid(), new("MENSUAL", null, null, null), default));
    }

    // ───────── Cupo de fundadores ─────────

    private static async Task<Guid> OrgFundadora(Mundo m, int n)
    {
        var o = new Organizacion { Id = Guid.NewGuid(), Nombre = "Fundadora " + n, Tipo = OrganizacionTipo.Escuela, Plan = PlanTipo.Fundador, SuscripcionHasta = Hoy.AddMonths(12) };
        m.Db.Organizaciones.Add(o);
        await m.Db.SaveChangesAsync();
        return o.Id;
    }

    [Fact]
    public async Task El_cupo_de_clubes_fundadores_es_de_10_y_lo_controla_el_servidor()
    {
        var m = Crear();
        var fundadoras = new List<Guid>();
        for (var i = 0; i < 9; i++) fundadoras.Add(await OrgFundadora(m, i));

        await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("FUNDADOR", null, null, null), default);        // la décima: entra
        Assert.Equal(19.90m, (await m.Svc.PagosAsync(m.Admin, m.OrgA, default)).Single().Importe);
        Assert.Equal(10, (await m.Svc.ResumenAsync(m.Admin, default)).FundadoresUsados);

        var e1 = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RegistrarPagoAsync(m.Admin, m.OrgB, new("FUNDADOR", null, null, null), default));
        Assert.Equal(("CUPO_FUNDADOR_AGOTADO", 409), (e1.Codigo, e1.Status));
        var e2 = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarAsync(m.Admin, m.OrgB, new("FUNDADOR", null, Hoy.AddMonths(12), null), default));
        Assert.Equal("CUPO_FUNDADOR_AGOTADO", e2.Codigo);
        Assert.Equal(PlanTipo.Prueba, m.B.Plan);

        // Una fundadora que ya lo es puede seguir pagando y renovando: no ocupa un hueco nuevo.
        await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgA, new("FUNDADOR", null, null, null), default);
        await m.Svc.CambiarAsync(m.Admin, fundadoras[0], new("FUNDADOR", null, Hoy.AddMonths(24), null), default);

        // Al pasar una a mensual se libera el hueco.
        await m.Svc.CambiarAsync(m.Admin, fundadoras[1], new("MENSUAL", null, Hoy.AddMonths(1), null), default);
        await m.Svc.RegistrarPagoAsync(m.Admin, m.OrgB, new("FUNDADOR", null, null, null), default);
    }
}
