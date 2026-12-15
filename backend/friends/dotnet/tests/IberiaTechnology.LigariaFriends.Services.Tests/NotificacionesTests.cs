using System.Text.Json;
using Xunit;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Amistosos;
using IberiaTechnology.LigariaFriends.Services.Application.Ligas;
using IberiaTechnology.LigariaFriends.Services.Application.Notificaciones;
using IberiaTechnology.LigariaFriends.Services.Application.Social;
using IberiaTechnology.LigariaFriends.Services.Application.Tienda;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Tests;

public class NotificacionesTests
{
    private sealed class Reloj(DateTimeOffset t) : TimeProvider { public DateTimeOffset Ahora = t; public override DateTimeOffset GetUtcNow() => Ahora; }
    private sealed class Ctx(DbContextOptions<LigariaFriendsDbContext> o) : LigariaFriendsDbContext(o);
    private sealed class Correo : INotificacionEmailSender
    {
        public bool Disponible { get; set; } = true; public bool Falla; public List<(string Para, string Titulo, string Cuerpo)> Enviados = [];
        public Task EnviarAsync(string d, string t, string c, CancellationToken ct) { if (Falla) throw new InvalidOperationException("smtp"); Enviados.Add((d, t, c)); return Task.CompletedTask; }
    }

    private sealed class Mundo
    {
        public Ctx Db = null!; public Reloj Reloj = null!; public Correo Correo = null!;
        public AmistososService Am = null!; public ConfirmacionesService Conf = null!; public LigasService Ligas = null!; public SocialService Social = null!;
        public TiendaService Tienda = null!; public NotificacionesService Notif = null!;
        public Guid Ana, Beto, Carla, Dueno, Shop, Grupo;
    }

    private static Usuario U(string n, CuentaTipo t = CuentaTipo.Jugador) => new() { Id = Guid.NewGuid(), Email = n.ToLower() + "@x.es", Nombre = n, TipoCuenta = t, Buscable = true };

    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new Ctx(o), Reloj = new Reloj(new DateTimeOffset(2026, 6, 1, 12, 30, 0, TimeSpan.Zero)), Correo = new Correo() };
        var ana = U("Ana"); var beto = U("Beto"); var carla = U("Carla"); var dueno = U("Tienda", CuentaTipo.Tienda);
        m.Db.Usuarios.AddRange(ana, beto, carla, dueno);
        var g = new Grupo { Id = Guid.NewGuid(), Nombre = "G", CodigoInvitacion = "ABCDEF0123", CreadoPor = ana.Id };
        m.Db.Grupos.Add(g);
        m.Db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = ana.Id, Rol = RolGrupo.Admin });
        foreach (var u in new[] { beto, carla }) m.Db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = u.Id, Rol = RolGrupo.Miembro });
        var shop = new Comercio { Id = Guid.NewGuid(), Nombre = "Shop", Tipo = ComercioTipo.Tienda, OwnerId = dueno.Id };
        m.Db.Comercios.Add(shop);
        m.Db.Pistas.Add(new Pista { Id = Guid.NewGuid(), ComercioId = shop.Id, Nombre = "Pista 1", PrecioHora = 20m });
        await m.Db.SaveChangesAsync();
        (m.Ana, m.Beto, m.Carla, m.Dueno, m.Shop, m.Grupo) = (ana.Id, beto.Id, carla.Id, dueno.Id, shop.Id, g.Id);
        m.Am = new AmistososService(m.Db, m.Reloj); m.Conf = new ConfirmacionesService(m.Db, m.Reloj); m.Ligas = new LigasService(m.Db, m.Reloj);
        m.Social = new SocialService(m.Db, m.Reloj); m.Tienda = new TiendaService(m.Db, m.Reloj); m.Notif = new NotificacionesService(m.Db, m.Correo, m.Reloj);
        return m;
    }

    private static readonly RegistrarResultadoRequest Gana = new([new(6, 1, null, null), new(6, 2, null, null)]);
    private static Task<List<NotificacionDto>> Bandeja(Mundo m, Guid u) => m.Notif.ListarAsync(u, 50, default);
    private static string Ruta(NotificacionDto n) => n.Datos.GetProperty("ruta").GetString()!;

    private static async Task<Guid> Amistoso(Mundo m) => await m.Am.CrearAsync(m.Ana, new(m.Grupo, "PADEL", [m.Ana], [m.Beto], 2, null, null), default);

    // ───────── Eventos que avisan ─────────
    [Fact]
    public async Task Registrar_un_resultado_avisa_a_los_demas_jugadores_pero_no_a_quien_lo_registra_ni_a_ajenos()
    {
        var m = await Crear();
        var id = await Amistoso(m);
        await m.Am.RegistrarResultadoAsync(m.Ana, id, Gana, default);
        Assert.Empty(await Bandeja(m, m.Ana)); Assert.Empty(await Bandeja(m, m.Carla));
        var n = Assert.Single(await Bandeja(m, m.Beto));
        Assert.Equal(("resultado_por_confirmar", "Resultado por confirmar", "amistoso", null), (n.Tipo, n.Titulo, Ruta(n), n.LeidaAt));
        Assert.Equal(id.ToString(), n.Datos.GetProperty("amistoso_id").GetString());
    }

    [Fact]
    public async Task Un_resultado_de_liga_avisa_a_los_jugadores_de_los_dos_participantes()
    {
        var m = await Crear();
        var liga = await m.Ligas.CrearAsync(m.Ana, m.Grupo, new("Liga", "PADEL", "INDIVIDUAL", 2), default);
        foreach (var (u, nom) in new[] { (m.Ana, "Ana"), (m.Beto, "Beto") }) await m.Ligas.AgregarParticipanteAsync(m.Ana, liga, new(nom, [u]), default);
        await m.Ligas.GenerarCalendarioAsync(m.Ana, liga, default);
        var p = (await m.Ligas.PartidosAsync(m.Ana, liga, default)).Single();
        await m.Ligas.RegistrarResultadoAsync(m.Ana, p.Id, p.LocalNombre == "Ana" ? Gana : new([new(1, 6, null, null), new(2, 6, null, null)]), default);
        var n = Assert.Single(await Bandeja(m, m.Beto));
        Assert.Equal(("partido", p.Id.ToString()), (Ruta(n), n.Datos.GetProperty("partido_id").GetString()));
        Assert.Empty(await Bandeja(m, m.Ana)); Assert.Empty(await Bandeja(m, m.Carla));
    }

    [Fact]
    public async Task Autorizar_el_borrado_avisa_a_todos_y_al_completarse_comunica_el_borrado()
    {
        var m = await Crear();
        var id = await Amistoso(m);
        await m.Am.RegistrarResultadoAsync(m.Ana, id, Gana, default);
        await m.Conf.AutorizarBorradoAsync(m.Ana, id, null, default);
        var n = (await Bandeja(m, m.Beto)).Single(x => x.Tipo == "borrado_partido");
        Assert.Equal("Borrado de partido autorizado", n.Titulo); Assert.Contains("Ana ha autorizado", n.Cuerpo); Assert.Contains("(1/2)", n.Cuerpo);
        Assert.Empty((await Bandeja(m, m.Ana)).Where(x => x.Tipo == "borrado_partido"));                                   // no a quien autoriza
        await m.Conf.AutorizarBorradoAsync(m.Ana, id, null, default);                                                       // repetir no vuelve a avisar
        Assert.Single((await Bandeja(m, m.Beto)).Where(x => x.Tipo == "borrado_partido"));
        Assert.True(await m.Conf.AutorizarBorradoAsync(m.Beto, id, null, default));
        var fin = (await Bandeja(m, m.Ana)).Single(x => x.Tipo == "borrado_partido");
        Assert.Equal("Partido borrado", fin.Titulo); Assert.Empty(await m.Am.ListarAsync(m.Ana, m.Grupo, default));
    }

    [Fact]
    public async Task Los_pedidos_avisan_a_la_tienda_y_al_cliente_segun_el_estado()
    {
        var m = await Crear();
        var prod = await m.Tienda.CrearProductoAsync(m.Dueno, new("Pelotas", 6.5m, null, null, null), default);
        var ped = await m.Tienda.SolicitarAsync(m.Ana, prod, 3, null, default);
        var nuevo = Assert.Single(await Bandeja(m, m.Dueno));
        Assert.Equal(("pedido_nuevo", "Nuevo pedido", "Pelotas x3 en Shop", "pedidos_recibidos"), (nuevo.Tipo, nuevo.Titulo, nuevo.Cuerpo, Ruta(nuevo)));
        await m.Tienda.CambiarEstadoAsync(m.Dueno, ped, "CONFIRMADO", default);
        var est = Assert.Single(await Bandeja(m, m.Ana));
        Assert.Equal(("pedido_estado", "Tu pedido está confirmado", "mis_pedidos"), (est.Tipo, est.Titulo, Ruta(est)));
        var ped2 = await m.Tienda.SolicitarAsync(m.Beto, prod, 1, null, default);
        await m.Tienda.CambiarEstadoAsync(m.Beto, ped2, "CANCELADO", default);
        Assert.Contains((await Bandeja(m, m.Dueno)), x => x.Tipo == "pedido_cancelado" && x.Cuerpo == "Pelotas x1 en Shop");
        Assert.Empty(await Bandeja(m, m.Beto));                                                                              // quien cancela no se avisa a sí mismo
    }

    [Fact]
    public async Task Una_reserva_avisa_al_dueno_del_club_con_la_hora_de_madrid()
    {
        var m = await Crear();
        var pista = await m.Db.Pistas.Select(p => p.Id).SingleAsync();
        await m.Tienda.ReservarAsync(m.Ana, pista, new DateTimeOffset(2026, 6, 2, 16, 0, 0, TimeSpan.Zero), default);        // 18:00 en Madrid (verano)
        var n = Assert.Single(await Bandeja(m, m.Dueno));
        Assert.Equal(("reserva_nueva", "Shop - Pista 1, 02/06 18:00"), (n.Tipo, n.Cuerpo));
    }

    [Fact]
    public async Task Un_mensaje_avisa_al_destinatario_con_el_nombre_del_remitente_y_recorta_el_texto()
    {
        var m = await Crear();
        await m.Social.EnviarAsync(m.Ana, m.Beto, new string('x', 300), default);
        var n = Assert.Single(await Bandeja(m, m.Beto));
        Assert.Equal(("mensaje", "Ana", 140, m.Ana.ToString()), (n.Tipo, n.Titulo, n.Cuerpo.Length, n.Datos.GetProperty("de").GetString()));
        Assert.Empty(await Bandeja(m, m.Ana));
    }

    // ───────── Preferencias ─────────
    [Fact]
    public async Task Las_preferencias_y_el_interruptor_general_deciden_si_se_avisa_y_por_donde()
    {
        var m = await Crear();
        async Task Avisa() { var id = await Amistoso(m); await m.Am.RegistrarResultadoAsync(m.Ana, id, Gana, default); }
        await m.Notif.GuardarPreferenciaAsync(m.Beto, "resultado_por_confirmar", new(false, true), default);                 // sin app, con email
        await Avisa();
        var n = Assert.Single(await Bandeja(m, m.Beto));
        Assert.NotNull(n.LeidaAt);                                                                                          // llega ya leído
        Assert.Equal("PENDIENTE", (await m.Db.Notificaciones.SingleAsync()).EmailEstado);
        await m.Notif.GuardarPreferenciaAsync(m.Beto, "resultado_por_confirmar", new(true, false), default);                 // con app, sin email
        await Avisa();
        Assert.Equal("OMITIDO", (await m.Db.Notificaciones.OrderBy(x => x.CreatedAt).ThenBy(x => x.Id).ToListAsync()).Count(x => x.EmailEstado == "OMITIDO") == 1 ? "OMITIDO" : "?");
        await m.Notif.GuardarPreferenciaAsync(m.Beto, "resultado_por_confirmar", new(false, false), default);                // ninguno
        var antes = await m.Db.Notificaciones.CountAsync(); await Avisa();
        Assert.Equal(antes, await m.Db.Notificaciones.CountAsync());
        await m.Notif.GuardarPreferenciaAsync(m.Beto, "resultado_por_confirmar", new(true, true), default);
        (await m.Db.Usuarios.FindAsync(m.Beto))!.Notificaciones = false;                                                    // interruptor general
        await m.Db.SaveChangesAsync(); await Avisa();
        Assert.Equal(antes, await m.Db.Notificaciones.CountAsync());
        Assert.Equal(new[] { true }, (await m.Notif.PreferenciasAsync(m.Beto, default)).Select(p => p.App && p.Email));
        await Assert.ThrowsAsync<NegocioException>(() => m.Notif.GuardarPreferenciaAsync(m.Beto, "  ", new(true, true), default));
    }

    // ───────── Bandeja ─────────
    [Fact]
    public async Task La_bandeja_es_privada_y_se_puede_marcar_leida_una_o_todas()
    {
        var m = await Crear();
        for (var i = 0; i < 3; i++) await m.Social.EnviarAsync(m.Ana, m.Beto, "hola " + i, default);
        var lista = await Bandeja(m, m.Beto);
        Assert.Equal(3, lista.Count); Assert.All(lista, x => Assert.Null(x.LeidaAt));
        Assert.Single(await m.Notif.ListarAsync(m.Beto, 1, default));                                                        // límite
        await m.Notif.MarcarLeidaAsync(m.Carla, lista[0].Id, default);                                                      // ajena: no hace nada
        Assert.All(await Bandeja(m, m.Beto), x => Assert.Null(x.LeidaAt));
        await m.Notif.MarcarLeidaAsync(m.Beto, lista[0].Id, default);
        Assert.Equal(1, (await Bandeja(m, m.Beto)).Count(x => x.LeidaAt != null));
        await m.Notif.MarcarTodasLeidasAsync(m.Beto, default);
        Assert.All(await Bandeja(m, m.Beto), x => Assert.NotNull(x.LeidaAt));
    }

    // ───────── Correo ─────────
    [Fact]
    public async Task El_correo_sale_una_vez_se_reintenta_con_limite_y_no_gasta_intentos_sin_smtp()
    {
        var m = await Crear();
        await m.Social.EnviarAsync(m.Ana, m.Beto, "hola", default);
        m.Correo.Disponible = false;
        Assert.Equal((0, 0), await m.Notif.EnviarPendientesAsync(default));
        Assert.Equal(0, (await m.Db.Notificaciones.SingleAsync()).EmailIntentos);                                           // sin SMTP no se consumen intentos
        m.Correo.Disponible = true; m.Correo.Falla = true;
        for (var i = 0; i < 7; i++) await m.Notif.EnviarPendientesAsync(default);
        var n = await m.Db.Notificaciones.SingleAsync();
        Assert.Equal(("ERROR", (short)NotificacionesService.MaxIntentos), (n.EmailEstado, n.EmailIntentos));
        n.EmailIntentos = 0; await m.Db.SaveChangesAsync(); m.Correo.Falla = false;
        Assert.Equal((1, 0), await m.Notif.EnviarPendientesAsync(default));
        Assert.Equal((1, 0), (m.Correo.Enviados.Count, 0));
        Assert.Equal(("beto@x.es", "Ana", "hola"), m.Correo.Enviados.Single());
        Assert.Equal((0, 0), await m.Notif.EnviarPendientesAsync(default));                                                 // no se reenvía
        Assert.Equal("ENVIADO", (await m.Db.Notificaciones.SingleAsync()).EmailEstado);
    }
}
