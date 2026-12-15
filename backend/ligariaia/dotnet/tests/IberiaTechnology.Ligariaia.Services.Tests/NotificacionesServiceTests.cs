using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Calendario;
using IberiaTechnology.Ligariaia.Services.Application.Entrenos;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Ligas;
using IberiaTechnology.Ligariaia.Services.Application.Notificaciones;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class NotificacionesServiceTests
{
    private static readonly string[] Roles = ["ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "JUGADOR", "TUTOR"];

    private sealed class FakeEmail : INotificacionEmailSender
    {
        public bool Disponible { get; set; } = true;
        public bool Falla { get; set; }
        public List<(string Destino, string Titulo)> Enviados { get; } = [];
        public Task EnviarAsync(string destino, string titulo, string cuerpo, CancellationToken ct)
        {
            if (Falla) throw new InvalidOperationException("SMTP caído");
            Enviados.Add((destino, titulo)); return Task.CompletedTask;
        }
    }

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public LigasService Ligas = null!; public EscuelaService Esc = null!; public CalendarioService Cal = null!;
        public EncuentrosService Enc = null!; public EntrenosService Ent = null!; public NotificacionesService Not = null!;
        public Notificador Avisos = null!; public FakeEmail Email = null!;
        public Guid Ayto, EscA, EscB, AdminAyto, AdminA, AdminB, EntrenadorA, MadreA, MadreB;
        public Guid Liga, EqA, EqB, JugA;
        public short Rol(string c) => Db.Roles.Single(r => r.Codigo == c).Id;
        public Task<List<Notificacion>> De(Guid u) => Db.Notificaciones.Where(n => n.UsuarioId == u).OrderBy(n => n.CreatedAt).ToListAsync();
    }

    private static Guid Org(Mundo m, string n, OrganizacionTipo t) { var o = new Organizacion { Id = Guid.NewGuid(), Nombre = n, Tipo = t }; m.Db.Organizaciones.Add(o); return o.Id; }
    private static Guid Usr(Mundo m, string mail) { var u = new Usuario { Id = Guid.NewGuid(), Email = mail }; m.Db.Usuarios.Add(u); return u.Id; }
    private static void Asig(Mundo m, Guid u, string rol, Guid? org) =>
        m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Rol(rol), OrganizacionId = org });

    /// <summary>Liga con dos equipos (uno por escuela, un jugador con madre cada uno, entrenador en el A) aún sin calendario.</summary>
    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new LigariaIaDbContext(o), Email = new FakeEmail() };
        short id = 1;
        foreach (var c in Roles) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        m.Ayto = Org(m, "Ayuntamiento", OrganizacionTipo.Ayuntamiento); m.EscA = Org(m, "Escuela A", OrganizacionTipo.Escuela); m.EscB = Org(m, "Escuela B", OrganizacionTipo.Escuela);
        m.AdminAyto = Usr(m, "ayto@x.es"); m.AdminA = Usr(m, "a@x.es"); m.AdminB = Usr(m, "b@x.es"); m.EntrenadorA = Usr(m, "e@x.es"); m.MadreA = Usr(m, "ma@x.es"); m.MadreB = Usr(m, "mb@x.es");
        m.Db.SaveChanges();
        Asig(m, m.AdminAyto, "ORGANIZADOR_LIGAS", m.Ayto); Asig(m, m.AdminA, "ADMIN_ESCUELAS", m.EscA); Asig(m, m.AdminB, "ADMIN_ESCUELAS", m.EscB);
        Asig(m, m.EntrenadorA, "ENTRENADOR", m.EscA); Asig(m, m.MadreA, "TUTOR", m.EscA); Asig(m, m.MadreB, "TUTOR", m.EscB);
        m.Db.SaveChanges();
        var acceso = new Acceso(m.Db);
        m.Avisos = new Notificador(m.Db, TimeProvider.System);
        m.Ligas = new LigasService(m.Db, acceso, TimeProvider.System, m.Avisos);
        m.Esc = new EscuelaService(m.Db, acceso, TimeProvider.System);
        var clasif = new Clasificador(m.Db);
        m.Cal = new CalendarioService(m.Db, m.Ligas, clasif, m.Avisos);
        m.Enc = new EncuentrosService(m.Db, m.Ligas, acceso, m.Cal, clasif, TimeProvider.System, m.Avisos);
        m.Ent = new EntrenosService(m.Db, acceso, TimeProvider.System, m.Avisos);
        m.Not = new NotificacionesService(m.Db, m.Email, TimeProvider.System);

        m.Liga = await m.Ligas.CrearLigaAsync(m.AdminAyto, m.Ayto, new("Liga", "TENIS", "MUNICIPAL", null, null, "PUBLICA", null, null, null, "LIGA", 6, 3, false, null), default);
        await m.Ligas.PublicarAsync(m.AdminAyto, m.Liga, default);
        foreach (var (admin, org, madre, n) in new[] { (m.AdminA, m.EscA, m.MadreA, "Equipo A"), (m.AdminB, m.EscB, m.MadreB, "Equipo B") })
        {
            var eq = (await m.Esc.CrearEquipoAsync(admin, org, new(n, "TENIS", null), default)).Id;
            var jug = (await m.Esc.CrearJugadorAsync(admin, org, new("Pablo " + n, "G", new DateOnly(2010, 1, 1)), default)).Id;
            await m.Esc.AnadirJugadorAsync(admin, eq, jug, default);
            m.Db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = madre, JugadorId = jug });
            if (org == m.EscA) { m.EqA = eq; m.JugA = jug; } else m.EqB = eq;
            await m.Db.SaveChangesAsync();
            await m.Ligas.InscribirAsync(admin, m.Liga, new(eq, null), default);
        }
        await m.Esc.AsignarEntrenadorAsync(m.AdminA, m.EqA, m.EntrenadorA, default);
        foreach (var i in await m.Db.Inscripciones.ToListAsync()) i.Estado = InscripcionEstado.Aceptada;
        await m.Db.SaveChangesAsync();
        m.Db.Notificaciones.RemoveRange(m.Db.Notificaciones); await m.Db.SaveChangesAsync(); // parte de cero
        return m;
    }

    private static Task Calendario(Mundo m) => m.Cal.GenerarCalendarioAsync(m.AdminAyto, m.Liga, new(null, null, null, null, null, null), default);

    // ───────── Bandeja y preferencias ─────────
    [Fact]
    public async Task Resolver_una_inscripcion_avisa_al_equipo_pero_no_a_quien_la_resuelve()
    {
        var m = await Crear();
        var insc = await m.Db.Inscripciones.FirstAsync(i => i.EquipoId == m.EqA);
        insc.Estado = InscripcionEstado.Pendiente; await m.Db.SaveChangesAsync();
        await m.Ligas.ResolverInscripcionAsync(m.AdminAyto, insc.Id, true, default);
        var n = Assert.Single(await m.De(m.MadreA));
        Assert.Equal(("inscripcion_estado", "Inscripción aceptada"), (n.Tipo, n.Titulo));
        Assert.Contains("«Liga»", n.Cuerpo); Assert.Contains("aceptada", n.Cuerpo);
        Assert.Single(await m.De(m.EntrenadorA));
        Assert.Empty(await m.De(m.AdminAyto)); // el autor no se avisa a sí mismo
        Assert.Empty(await m.De(m.MadreB));
    }

    [Fact]
    public async Task Generar_el_calendario_avisa_a_los_equipos_inscritos()
    {
        var m = await Crear();
        await Calendario(m);
        foreach (var u in new[] { m.MadreA, m.MadreB, m.EntrenadorA }) Assert.Equal("competicion_en_curso", Assert.Single(await m.De(u)).Tipo);
    }

    [Fact]
    public async Task Las_preferencias_se_respetan_app_desactivada_queda_leida_email_desactivado_se_omite_y_ambas_no_crean_aviso()
    {
        var m = await Crear();
        await m.Not.GuardarPreferenciaAsync(m.MadreA, "competicion_en_curso", new(false, true), default);
        await m.Not.GuardarPreferenciaAsync(m.MadreB, "competicion_en_curso", new(true, false), default);
        await m.Not.GuardarPreferenciaAsync(m.EntrenadorA, "competicion_en_curso", new(false, false), default);
        await Calendario(m);
        var a = Assert.Single(await m.De(m.MadreA)); Assert.NotNull(a.LeidaAt); Assert.Equal(Notificacion.EmailPendiente, a.EmailEstado);
        var b = Assert.Single(await m.De(m.MadreB)); Assert.Null(b.LeidaAt); Assert.Equal(Notificacion.EmailOmitido, b.EmailEstado);
        Assert.Empty(await m.De(m.EntrenadorA));
        Assert.Equal(3, (await m.Not.PreferenciasAsync(m.MadreA, default)).Count + 2);
        await m.Not.GuardarPreferenciaAsync(m.MadreA, "competicion_en_curso", new(true, true), default); // upsert, sin duplicar
        Assert.Single(await m.Not.PreferenciasAsync(m.MadreA, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Not.GuardarPreferenciaAsync(m.MadreA, "  ", new(true, true), default));
    }

    [Fact]
    public async Task La_bandeja_es_privada_se_lista_por_fecha_y_se_marca_leida()
    {
        var m = await Crear();
        await Calendario(m);
        var x = Assert.Single(await m.Not.ListarAsync(m.MadreA, 50, default));
        Assert.Null(x.LeidaAt); Assert.Equal("competicion", x.Datos.GetProperty("ruta").GetString());
        await m.Not.MarcarLeidaAsync(m.MadreB, x.Id, default); // ajena: no hace nada
        Assert.Null((await m.Not.ListarAsync(m.MadreA, 50, default)).Single().LeidaAt);
        await m.Not.MarcarLeidaAsync(m.MadreA, x.Id, default);
        Assert.NotNull((await m.Not.ListarAsync(m.MadreA, 50, default)).Single().LeidaAt);
        await m.Not.MarcarTodasLeidasAsync(m.MadreB, default);
        Assert.All(await m.Not.ListarAsync(m.MadreB, 50, default), n => Assert.NotNull(n.LeidaAt));
        Assert.Empty(await m.Not.ListarAsync(Guid.NewGuid(), 50, default));
    }

    // ───────── Encuentros ─────────
    [Fact]
    public async Task Programar_reprogramar_aplazar_y_suspender_avisan_a_los_dos_equipos_salvo_al_autor()
    {
        var m = await Crear();
        await Calendario(m);
        m.Db.Notificaciones.RemoveRange(m.Db.Notificaciones); await m.Db.SaveChangesAsync();
        var e = (await m.Db.Encuentros.SingleAsync()).Id;
        var f = DateTimeOffset.UtcNow.AddDays(3);
        await m.Enc.ProgramarAsync(m.AdminAyto, e, new(f, "Club", "Pista 1", null), default);
        var n1 = Assert.Single(await m.De(m.MadreA));
        Assert.Equal("Partido programado", n1.Titulo); Assert.Contains("Club · Pista 1", n1.Cuerpo);
        Assert.Single(await m.De(m.MadreB)); Assert.Empty(await m.De(m.AdminAyto));
        await m.Enc.ProgramarAsync(m.AdminAyto, e, new(f.AddHours(2), "Club", "Pista 1", null), default);
        Assert.Equal("Partido reprogramado", (await m.De(m.MadreA)).Last().Titulo);
        await m.Enc.ProgramarAsync(m.AdminAyto, e, new(f.AddHours(2), "Club", "Pista 1", null), default); // sin cambios: sin aviso
        Assert.Equal(2, (await m.De(m.MadreA)).Count);
        await m.Enc.CambiarEstadoAsync(m.AdminAyto, e, "APLAZADO", default);
        Assert.Equal("Partido aplazado", (await m.De(m.MadreB)).Last().Titulo);
        await m.Enc.CambiarEstadoAsync(m.AdminAyto, e, "SUSPENDIDO", default);
        Assert.Equal("Partido suspendido", (await m.De(m.MadreB)).Last().Titulo);
    }

    [Fact]
    public async Task Registrar_el_resultado_avisa_a_los_dos_equipos_y_corregirlo_vuelve_a_avisar()
    {
        var m = await Crear();
        await Calendario(m);
        m.Db.Notificaciones.RemoveRange(m.Db.Notificaciones); await m.Db.SaveChangesAsync();
        var e = await m.Db.Encuentros.Include(x => x.LocalInscripcion).Include(x => x.VisitanteInscripcion).SingleAsync();
        var partidos = await m.Db.Partidos.Where(p => p.EncuentroId == e.Id).OrderBy(p => p.Orden).ToListAsync();
        var jl = await m.Db.EquiposMiembros.Where(x => x.EquipoId == e.LocalInscripcion.EquipoId).Select(x => x.JugadorId).ToListAsync();
        var jv = await m.Db.EquiposMiembros.Where(x => x.EquipoId == e.VisitanteInscripcion!.EquipoId).Select(x => x.JugadorId).ToListAsync();
        ResultadoRequest R(bool local) => new(null, partidos.Select(p => new PartidoResultado(p.Orden, p.Tipo == PartidoTipo.Dobles ? jl : [jl[0]], p.Tipo == PartidoTipo.Dobles ? jv : [jv[0]],
            local ? [[6, 3], [6, 4]] : [[3, 6], [4, 6]])).ToList());
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.Id, R(true), default);
        var n = Assert.Single(await m.De(m.MadreA));
        Assert.Equal(("resultado_registrado", "Resultado registrado"), (n.Tipo, n.Titulo));
        Assert.Matches(@"Equipo [AB] \d+ - \d+ Equipo [AB]", n.Cuerpo);
        Assert.Single(await m.De(m.MadreB)); Assert.Empty(await m.De(m.AdminAyto));
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.Id, R(false), default);
        Assert.Equal(2, (await m.De(m.MadreA)).Count);
    }

    // ───────── Entrenos y convocatorias ─────────
    [Fact]
    public async Task Los_entrenos_futuros_avisan_a_la_familia_y_los_pasados_no()
    {
        var m = await Crear();
        var f = DateTimeOffset.UtcNow.AddDays(2);
        var id = await m.Ent.CrearEntrenoAsync(m.EntrenadorA, new(m.EqA, f, 60, "Pista 3", null), default);
        var n = Assert.Single(await m.De(m.MadreA));
        Assert.Equal(("entreno", "Nuevo entreno"), (n.Tipo, n.Titulo)); Assert.Contains("Equipo A", n.Cuerpo); Assert.Contains("Pista 3", n.Cuerpo);
        Assert.Empty(await m.De(m.EntrenadorA)); Assert.Empty(await m.De(m.MadreB));
        await m.Ent.ActualizarEntrenoAsync(m.EntrenadorA, id, new(m.EqA, f.AddHours(1), 60, "Pista 3", null), default);
        Assert.Equal("Entreno modificado", (await m.De(m.MadreA)).Last().Titulo);
        await m.Ent.ActualizarEntrenoAsync(m.EntrenadorA, id, new(m.EqA, f.AddHours(1), 60, "Pista 3", null), default); // sin cambios
        Assert.Equal(2, (await m.De(m.MadreA)).Count);
        await m.Ent.EliminarEntrenoAsync(m.EntrenadorA, id, default);
        Assert.Equal("Entreno cancelado", (await m.De(m.MadreA)).Last().Titulo);
        var antes = (await m.De(m.MadreA)).Count;
        var pasado = await m.Ent.CrearEntrenoAsync(m.AdminA, new(m.EqA, DateTimeOffset.UtcNow.AddDays(-3), 60, null, null), default);
        await m.Ent.EliminarEntrenoAsync(m.AdminA, pasado, default);
        Assert.Equal(antes + 0, (await m.De(m.MadreA)).Count); // ni crear ni borrar un entreno ya pasado genera aviso
    }

    [Fact]
    public async Task Convocar_avisa_a_las_familias_de_los_nuevos_y_responder_avisa_al_entrenador()
    {
        var m = await Crear();
        await Calendario(m);
        var e = await m.Db.Encuentros.SingleAsync(); e.FechaHora = DateTimeOffset.UtcNow.AddDays(5); await m.Db.SaveChangesAsync();
        m.Db.Notificaciones.RemoveRange(m.Db.Notificaciones); await m.Db.SaveChangesAsync();
        await m.Ent.ConvocarAsync(m.EntrenadorA, e.Id, new(m.EqA, [m.JugA]), default);
        var n = Assert.Single(await m.De(m.MadreA));
        Assert.Equal("convocatoria", n.Tipo); Assert.Contains("convocatoria por confirmar", n.Titulo);
        await m.Ent.ConvocarAsync(m.EntrenadorA, e.Id, new(m.EqA, [m.JugA]), default); // ya convocado: no se repite
        Assert.Single(await m.De(m.MadreA));
        await m.Ent.ResponderAsync(m.MadreA, e.Id, new(m.JugA, false), default);
        var r = Assert.Single(await m.De(m.EntrenadorA));
        Assert.Contains("no puede asistir", r.Titulo);
        await m.Ent.ResponderAsync(m.MadreA, e.Id, new(m.JugA, false), default); // misma respuesta: sin aviso
        Assert.Single(await m.De(m.EntrenadorA));
        await m.Ent.ResponderAsync(m.MadreA, e.Id, new(m.JugA, true), default);
        Assert.Contains("asistirá", (await m.De(m.EntrenadorA)).Last().Titulo);
    }

    // ───────── Correo ─────────
    [Fact]
    public async Task Los_avisos_pendientes_se_envian_por_correo_y_los_fallos_se_reintentan_con_limite()
    {
        var m = await Crear();
        await Calendario(m);
        var (ok, ko) = await m.Not.EnviarPendientesAsync(default);
        Assert.Equal((3, 0), (ok, ko));
        Assert.Contains(("ma@x.es", "Calendario disponible"), m.Email.Enviados);
        Assert.All(await m.Db.Notificaciones.ToListAsync(), n => { Assert.Equal(Notificacion.EmailEnviado, n.EmailEstado); Assert.NotNull(n.EmailEnviadoAt); });
        Assert.Equal((0, 0), await m.Not.EnviarPendientesAsync(default)); // nada más que enviar

        var e = await m.Db.Encuentros.SingleAsync();
        await m.Enc.ProgramarAsync(m.AdminAyto, e.Id, new(DateTimeOffset.UtcNow.AddDays(1), null, null, null), default);
        m.Email.Falla = true;
        for (var i = 0; i < NotificacionesService.MaxIntentos + 2; i++) await m.Not.EnviarPendientesAsync(default);
        var fallidas = await m.Db.Notificaciones.Where(n => n.EmailEstado == Notificacion.EmailError).ToListAsync();
        Assert.NotEmpty(fallidas); Assert.All(fallidas, n => Assert.Equal(NotificacionesService.MaxIntentos, n.EmailIntentos));
        m.Email.Falla = false; m.Email.Disponible = false;
        Assert.Equal((0, 0), await m.Not.EnviarPendientesAsync(default)); // sin SMTP no se consumen intentos
    }

    [Fact]
    public async Task Sin_smtp_disponible_los_avisos_quedan_pendientes()
    {
        var m = await Crear();
        m.Email.Disponible = false;
        await Calendario(m);
        Assert.Equal((0, 0), await m.Not.EnviarPendientesAsync(default));
        Assert.All(await m.Db.Notificaciones.ToListAsync(), n => { Assert.Equal(Notificacion.EmailPendiente, n.EmailEstado); Assert.Equal(0, n.EmailIntentos); });
    }
}

