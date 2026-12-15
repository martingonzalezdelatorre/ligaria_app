using Xunit;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Amistosos;
using IberiaTechnology.LigariaFriends.Services.Application.Grupos;
using IberiaTechnology.LigariaFriends.Services.Application.Social;
using IberiaTechnology.LigariaFriends.Services.Application.Tienda;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Tests;

public class TiendaTests
{
    private sealed class Reloj(DateTimeOffset t) : TimeProvider { public DateTimeOffset Ahora = t; public override DateTimeOffset GetUtcNow() => Ahora; }
    private sealed class Ctx(DbContextOptions<LigariaFriendsDbContext> o) : LigariaFriendsDbContext(o);
    private sealed class Sin : IInvitacionGrupoNotifier { public Task EnviarAsync(string d, string g, string i, string e, CancellationToken ct) => Task.CompletedTask; }

    private sealed class Mundo
    {
        public Ctx Db = null!; public Reloj Reloj = null!; public TiendaService Svc = null!;
        public Guid Dueno, Otra, Ana, Beto, Club, Pista, ClubDueno, Shop;
    }

    private static Usuario U(string n, CuentaTipo t = CuentaTipo.Jugador, string? apodo = null) => new() { Id = Guid.NewGuid(), Email = n + "@x.es", Nombre = n, Apodo = apodo, TipoCuenta = t };

    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new Ctx(o), Reloj = new Reloj(new DateTimeOffset(2026, 6, 1, 12, 30, 0, TimeSpan.Zero)) };
        var dueno = U("Tienda", CuentaTipo.Tienda); var otra = U("OtraTienda", CuentaTipo.Tienda); var clubDueno = U("Club", CuentaTipo.Tienda);
        var ana = U("Ana"); var beto = U("Beto", apodo: "Betito");
        m.Db.Usuarios.AddRange(dueno, otra, clubDueno, ana, beto);
        var shop = new Comercio { Id = Guid.NewGuid(), Nombre = "Shop", Tipo = ComercioTipo.Tienda, OwnerId = dueno.Id };
        var shop2 = new Comercio { Id = Guid.NewGuid(), Nombre = "Otra", Tipo = ComercioTipo.Tienda, OwnerId = otra.Id };
        var club = new Comercio { Id = Guid.NewGuid(), Nombre = "Club Centro", Tipo = ComercioTipo.Club, OwnerId = clubDueno.Id, Ciudad = "Madrid" };
        m.Db.Comercios.AddRange(shop, shop2, club);
        var pista = new Pista { Id = Guid.NewGuid(), ComercioId = club.Id, Nombre = "Pista 1", PrecioHora = 24m, Cubierta = true };
        m.Db.Pistas.Add(pista);
        await m.Db.SaveChangesAsync();
        (m.Dueno, m.Otra, m.ClubDueno, m.Ana, m.Beto, m.Club, m.Pista, m.Shop) = (dueno.Id, otra.Id, clubDueno.Id, ana.Id, beto.Id, club.Id, pista.Id, shop.Id);
        m.Svc = new TiendaService(m.Db, m.Reloj);
        return m;
    }

    private static GuardarProductoRequest Prod(string n = "Pala", decimal p = 129.9m) => new(n, p, "Palas", "Carbono", null);
    private static DateTimeOffset Hora(Mundo m, int horas) => new DateTimeOffset(2026, 6, 1, 12, 0, 0, TimeSpan.Zero).AddHours(horas);

    // ───────── Catálogo y perfil Tienda ─────────
    [Fact]
    public async Task El_catalogo_lo_ve_cualquiera_y_la_tienda_gestiona_solo_el_suyo()
    {
        var m = await Crear();
        Assert.Equal(new[] { "Club Centro", "Otra", "Shop" }, (await m.Svc.ComerciosAsync(default)).Select(c => c.Nombre));
        var id = await m.Svc.CrearProductoAsync(m.Dueno, Prod(), default);
        var p = Assert.Single(await m.Svc.ProductosAsync(m.Shop, default));
        Assert.Equal((id, "Pala", 129.9m, "Palas"), (p.Id, p.Nombre, p.Precio, p.Categoria));
        Assert.Single(await m.Svc.MisProductosAsync(m.Dueno, default));
        Assert.Empty(await m.Svc.MisProductosAsync(m.Otra, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarProductoAsync(m.Otra, id, Prod("Robada"), default));     // de otra tienda
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarProductoAsync(m.Otra, id, default));
        await m.Svc.ActualizarProductoAsync(m.Dueno, id, new("  Pala Pro ", 99m, "  ", "", "https://x.es/a.png"), default);
        var q = Assert.Single(await m.Svc.MisProductosAsync(m.Dueno, default));
        Assert.Equal(("Pala Pro", 99m, null, null, "https://x.es/a.png"), (q.Nombre, q.Precio, q.Categoria, q.Descripcion, q.ImagenUrl));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.MiTiendaAsync(m.Ana, default));                                   // un jugador no tiene tienda
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.MiTiendaAsync(m.ClubDueno, default));                              // un club no es TIENDA
    }

    [Fact]
    public async Task Los_datos_del_producto_y_de_la_tienda_se_validan()
    {
        var m = await Crear();
        Task Crea(GuardarProductoRequest r) => m.Svc.CrearProductoAsync(m.Dueno, r, default);
        await Assert.ThrowsAsync<NegocioException>(() => Crea(Prod("  ")));
        await Assert.ThrowsAsync<NegocioException>(() => Crea(Prod(p: -1)));
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new("A", 1m, null, null, "javascript:alert(1)")));                   // solo http(s)
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new("A", 1m, null, null, "no-es-url")));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarTiendaAsync(m.Dueno, new("", null, null), default));
        var t = await m.Svc.ActualizarTiendaAsync(m.Dueno, new(" Mi Tienda ", " Palas ", ""), default);
        Assert.Equal(("Mi Tienda", "Palas", null), (t.Nombre, t.Descripcion, t.Ciudad));
    }

    [Fact]
    public async Task Borrar_un_producto_conserva_los_pedidos_ya_hechos()
    {
        var m = await Crear();
        var prod = await m.Svc.CrearProductoAsync(m.Dueno, Prod("Pelotas", 6.5m), default);
        await m.Svc.SolicitarAsync(m.Ana, prod, 3, "para el sábado", default);
        await m.Svc.EliminarProductoAsync(m.Dueno, prod, default);
        var ped = Assert.Single(await m.Svc.PedidosRecibidosAsync(m.Dueno, default));
        Assert.Equal(("Pelotas", 3, 6.5m), (ped.Producto, ped.Cantidad, ped.PrecioUnitario));
        Assert.Null((await m.Db.Pedidos.SingleAsync()).ProductoId);
    }

    // ───────── Pedidos ─────────
    [Fact]
    public async Task Un_pedido_guarda_el_precio_del_momento_y_lo_ve_la_tienda_con_los_datos_del_cliente()
    {
        var m = await Crear();
        var prod = await m.Svc.CrearProductoAsync(m.Dueno, Prod("Pack pelotas", 6.5m), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.SolicitarAsync(m.Ana, prod, 0, null, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.SolicitarAsync(m.Ana, prod, 100, null, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.SolicitarAsync(m.Ana, Guid.NewGuid(), 1, null, default));
        var id = await m.Svc.SolicitarAsync(m.Ana, prod, 4, "  Las recojo el sábado ", default);
        await m.Svc.ActualizarProductoAsync(m.Dueno, prod, Prod("Pack pelotas", 9m), default);                                    // el precio sube después
        var mio = Assert.Single(await m.Svc.MisPedidosAsync(m.Ana, default));
        Assert.Equal((id, "Shop", "Pack pelotas", 4, 6.5m, "Las recojo el sábado", "PENDIENTE", null), (mio.Id, mio.Comercio, mio.Producto, mio.Cantidad, mio.PrecioUnitario, mio.Nota, mio.Estado, mio.Solicitante));
        var rec = Assert.Single(await m.Svc.PedidosRecibidosAsync(m.Dueno, default));
        Assert.Equal(("Ana", "Ana@x.es".ToLower()), (rec.Solicitante, rec.Email!.ToLower()));
        Assert.Empty(await m.Svc.PedidosRecibidosAsync(m.Otra, default));                                                           // otra tienda no lo ve
        Assert.Empty(await m.Svc.MisPedidosAsync(m.Beto, default));
    }

    [Fact]
    public async Task Cambiar_el_estado_de_un_pedido_respeta_los_roles_y_los_estados_cerrados()
    {
        var m = await Crear();
        var prod = await m.Svc.CrearProductoAsync(m.Dueno, Prod(), default);
        var id = await m.Svc.SolicitarAsync(m.Ana, prod, 1, null, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarEstadoAsync(m.Beto, id, "CANCELADO", default));               // ajeno
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarEstadoAsync(m.Otra, id, "CONFIRMADO", default));              // otra tienda
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarEstadoAsync(m.Ana, id, "CONFIRMADO", default));               // el cliente no confirma
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarEstadoAsync(m.Dueno, id, "CANCELADO", default));              // la tienda no cancela
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarEstadoAsync(m.Dueno, id, "INVENTADO", default));
        await m.Svc.CambiarEstadoAsync(m.Dueno, id, "CONFIRMADO", default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarEstadoAsync(m.Ana, id, "CANCELADO", default));                // ya no está pendiente
        await m.Svc.CambiarEstadoAsync(m.Dueno, id, "ENTREGADO", default);
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CambiarEstadoAsync(m.Dueno, id, "CONFIRMADO", default));    // cerrado
        Assert.Equal("PEDIDO_CERRADO", e.Codigo);
        var id2 = await m.Svc.SolicitarAsync(m.Ana, prod, 2, null, default);
        await m.Svc.CambiarEstadoAsync(m.Ana, id2, "CANCELADO", default);                                                           // el cliente cancela el suyo pendiente
        Assert.Equal("CANCELADO", (await m.Svc.MisPedidosAsync(m.Ana, default)).Single(x => x.Id == id2).Estado);
    }

    // ───────── Pistas y reservas ─────────
    [Fact]
    public async Task Reservar_una_pista_exige_hora_en_punto_futura_y_libre()
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ReservarAsync(m.Ana, m.Pista, Hora(m, 2).AddMinutes(30), default));  // no es en punto
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ReservarAsync(m.Ana, m.Pista, Hora(m, 0), default));                 // ya pasó (son las 12:30)
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ReservarAsync(m.Ana, Guid.NewGuid(), Hora(m, 2), default));          // pista inexistente
        var id = await m.Svc.ReservarAsync(m.Ana, m.Pista, Hora(m, 2), default);
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ReservarAsync(m.Beto, m.Pista, Hora(m, 2), default));
        Assert.Equal("HORA_RESERVADA", e.Codigo);
        await m.Svc.ReservarAsync(m.Beto, m.Pista, Hora(m, 3), default);                                                           // otra hora sí
        Assert.Equal(new[] { Hora(m, 2), Hora(m, 3) }, await m.Svc.OcupadasAsync(m.Pista, Hora(m, 0), Hora(m, 24), default));
        Assert.Empty(await m.Svc.OcupadasAsync(m.Pista, Hora(m, 4), Hora(m, 24), default));
        var r = Assert.Single(await m.Svc.MisReservasAsync(m.Ana, default));
        Assert.Equal((id, "Pista 1", "Club Centro", Hora(m, 2), 24m), (r.Id, r.Pista, r.Club, r.Inicio, r.Precio));
    }

    [Fact]
    public async Task Cancelar_una_reserva_es_solo_de_quien_la_hizo_y_mientras_no_haya_empezado()
    {
        var m = await Crear();
        var id = await m.Svc.ReservarAsync(m.Ana, m.Pista, Hora(m, 2), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CancelarReservaAsync(m.Beto, id, default));
        m.Reloj.Ahora = Hora(m, 2);                                                                                                 // justo cuando empieza
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CancelarReservaAsync(m.Ana, id, default));
        m.Reloj.Ahora = Hora(m, 1);
        await m.Svc.CancelarReservaAsync(m.Ana, id, default);
        Assert.Empty(await m.Svc.MisReservasAsync(m.Ana, default));
        await m.Svc.ReservarAsync(m.Beto, m.Pista, Hora(m, 2), default);                                                            // la hora vuelve a estar libre
    }

    [Fact]
    public async Task El_dueno_del_club_gestiona_sus_pistas_y_al_borrar_una_se_van_sus_reservas()
    {
        var m = await Crear();
        var id = await m.Svc.CrearPistaAsync(m.ClubDueno, new(" Pista 2 ", null, 20m, false), default);
        var p = (await m.Svc.PistasAsync(m.Club, default)).Single(x => x.Id == id);
        Assert.Equal(("Pista 2", "Pádel", 20m, false), (p.Nombre, p.Deporte, p.PrecioHora, p.Cubierta));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarPistaAsync(m.Dueno, id, new("X", "Pádel", 1m, false), default));   // otra cuenta
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearPistaAsync(m.Ana, new("X", "Pádel", 1m, false), default));              // un jugador no tiene club
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearPistaAsync(m.ClubDueno, new("X", "Pádel", -1m, false), default));
        await m.Svc.ActualizarPistaAsync(m.ClubDueno, id, new("Pista 2", "Tenis", 22m, true), default);
        Assert.Equal(("Tenis", 22m, true), ((await m.Svc.PistasAsync(m.Club, default)).Single(x => x.Id == id) is var q ? (q.Deporte, q.PrecioHora, q.Cubierta) : default));
        await m.Svc.ReservarAsync(m.Ana, id, Hora(m, 5), default);
        await m.Svc.EliminarPistaAsync(m.ClubDueno, id, default);
        Assert.Single(await m.Svc.PistasAsync(m.Club, default));
        Assert.Empty(await m.Svc.MisReservasAsync(m.Ana, default));
    }

    // ───────── Las cuentas de tienda no usan funciones de jugador ─────────
    [Fact]
    public async Task Una_cuenta_de_tienda_no_puede_usar_grupos_amigos_mensajes_ni_amistosos()
    {
        var m = await Crear();
        var env = new Sin();
        var grupos = new GruposService(m.Db, env, m.Reloj);
        var social = new SocialService(m.Db, m.Reloj);
        var am = new AmistososService(m.Db, m.Reloj);
        await Assert.ThrowsAsync<NegocioException>(() => grupos.CrearAsync(m.Dueno, new("Mi grupo", null), default));
        var g = await grupos.CrearAsync(m.Ana, new("Grupo", null), default);                                                         // un jugador sí
        var codigo = (await grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await Assert.ThrowsAsync<NegocioException>(() => grupos.UnirseAsync(m.Dueno, new(codigo, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => grupos.AnadirContactoAGrupoAsync(m.Ana, g, m.Dueno, default));
        await Assert.ThrowsAsync<NegocioException>(() => social.EnviarAsync(m.Ana, m.Dueno, "hola", default));                       // jugador → tienda
        await Assert.ThrowsAsync<NegocioException>(() => social.EnviarAsync(m.Dueno, m.Ana, "hola", default));                       // tienda → jugador
        await Assert.ThrowsAsync<NegocioException>(() => social.AnadirAmigoAsync(m.Ana, m.Dueno, default));
        Assert.False(await social.PuedeTratarAsync(m.Ana, m.Dueno, default));
        Assert.Empty(await social.BuscarAsync(m.Dueno, null, null, null, 50, default));                                              // no busca jugadores
        await Assert.ThrowsAsync<NegocioException>(() => am.CrearAsync(m.Dueno, new(null, "PADEL", [m.Dueno], [m.Ana], 2, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => am.CrearAsync(m.Ana, new(g, "PADEL", [m.Ana], [m.Dueno], 2, null, null), default));
    }

    [Fact]
    public async Task Una_cuenta_de_tienda_si_puede_reservar_y_pedir_como_cliente()
    {
        var m = await Crear();
        await m.Svc.ReservarAsync(m.Dueno, m.Pista, Hora(m, 2), default);
        var prod = await m.Svc.CrearProductoAsync(m.Otra, Prod(), default);
        await m.Svc.SolicitarAsync(m.Dueno, prod, 1, null, default);
        Assert.Single(await m.Svc.MisReservasAsync(m.Dueno, default)); Assert.Single(await m.Svc.MisPedidosAsync(m.Dueno, default));
    }
}
