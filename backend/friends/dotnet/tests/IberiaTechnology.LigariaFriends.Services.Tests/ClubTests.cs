using Xunit;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Clubes;
using IberiaTechnology.LigariaFriends.Services.Application.Tienda;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Tests;

public class ClubTests
{
    private sealed class Reloj(DateTimeOffset t) : TimeProvider { public override DateTimeOffset GetUtcNow() => t; }
    private sealed class Ctx(DbContextOptions<LigariaFriendsDbContext> o) : LigariaFriendsDbContext(o);
    private sealed record Mundo(Ctx Db, ClubService Club, TiendaService Store, Guid Dueno, Guid Ana, Guid ClubId);

    // Lunes 1 de junio de 2026; en Madrid son UTC+2.
    private static readonly DateOnly Lunes = new(2026, 6, 1);
    private static DateTimeOffset Utc(int h, int m = 0) => new(2026, 6, 1, h, m, 0, TimeSpan.Zero);
    private static GuardarClubPistaRequest Pista(int dur = 90, bool activa = false) => new("Central", "padel", true, dur, 20m, null, null, activa);

    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var db = new Ctx(o);
        var dueno = new Usuario { Id = Guid.NewGuid(), Email = "club@x.es", Nombre = "Club", TipoCuenta = CuentaTipo.Tienda };
        var ana = new Usuario { Id = Guid.NewGuid(), Email = "ana@x.es", Nombre = "Ana" };
        var club = new Comercio { Id = Guid.NewGuid(), Nombre = "Club Norte", Tipo = ComercioTipo.Club, OwnerId = dueno.Id };
        db.Usuarios.AddRange(dueno, ana);
        db.Comercios.Add(club);
        await db.SaveChangesAsync();
        var reloj = new Reloj(Utc(0));
        return new(db, new ClubService(db, reloj), new TiendaService(db, reloj), dueno.Id, ana.Id, club.Id);
    }

    private static async Task<Guid> Publicada(Mundo m, params FranjaDto[] franjas)
    {
        var id = await m.Club.CrearPistaAsync(m.Dueno, Pista(), default);
        await m.Club.GuardarFranjasAsync(m.Dueno, id, franjas, default);
        await m.Club.ActualizarPistaAsync(m.Dueno, id, Pista(activa: true), default);
        return id;
    }

    [Fact]
    public async Task Un_club_no_se_ve_en_la_app_hasta_publicar_una_pista_con_franjas()
    {
        var m = await Crear();
        var id = await m.Club.CrearPistaAsync(m.Dueno, Pista(), default);
        Assert.Empty(await m.Store.ComerciosAsync(default));
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.Club.ActualizarPistaAsync(m.Dueno, id, Pista(activa: true), default));
        Assert.Equal("SIN_FRANJAS", e.Codigo);
        await m.Club.GuardarFranjasAsync(m.Dueno, id, [new(1, "10:00", "13:00", 20m, true)], default);
        await m.Club.ActualizarPistaAsync(m.Dueno, id, Pista(activa: true), default);
        Assert.Single(await m.Store.ComerciosAsync(default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Club.PistasAsync(m.Ana, default));   // un jugador no tiene club
    }

    [Fact]
    public async Task Los_turnos_salen_de_las_franjas_con_su_precio_y_las_excepciones_mandan()
    {
        var m = await Crear();
        var id = await Publicada(m, new(1, "10:00", "13:00", 20m, true), new(1, "17:00", "18:30", 30m, true), new(1, "20:00", "21:30", 30m, false));
        var t = await m.Store.DisponibilidadAsync(id, Lunes, 1, default);
        Assert.Equal([(Utc(8), 30m, "LIBRE"), (Utc(9, 30), 30m, "LIBRE"), (Utc(15), 45m, "LIBRE"), (Utc(18), 45m, "NO_DISPONIBLE")], t.Select(x => (x.Inicio, x.Precio, x.Estado)));

        await m.Club.CrearExcepcionAsync(m.Dueno, id, new(Lunes, "10:00", "11:00", false, null, "Torneo"), default);
        await m.Club.CrearExcepcionAsync(m.Dueno, id, new(Lunes, "17:00", "19:00", true, 40m, null), default);
        t = await m.Store.DisponibilidadAsync(id, Lunes, 1, default);
        Assert.Equal(("NO_DISPONIBLE", 60m), (t[0].Estado, t[2].Precio));
    }

    [Fact]
    public async Task Las_franjas_no_pueden_solaparse_ni_empezar_a_horas_sueltas()
    {
        var m = await Crear();
        var id = await m.Club.CrearPistaAsync(m.Dueno, Pista(), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Club.GuardarFranjasAsync(m.Dueno, id, [new(1, "10:00", "13:00", 1m, true), new(1, "12:00", "14:00", 1m, true)], default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Club.GuardarFranjasAsync(m.Dueno, id, [new(1, "10:15", "13:00", 1m, true)], default));
    }

    [Fact]
    public async Task Las_reservas_no_se_solapan_guardan_el_precio_y_el_club_puede_cancelarlas()
    {
        var m = await Crear();
        var id = await Publicada(m, new FranjaDto(1, "10:00", "13:00", 20m, true));
        await Assert.ThrowsAsync<NegocioException>(() => m.Store.ReservarAsync(m.Ana, id, Utc(9), default));   // no es el inicio de un turno
        var reserva = await m.Store.ReservarAsync(m.Ana, id, Utc(8), default);
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.Club.ReservarAsync(m.Dueno, new(id, Utc(8), "Luis"), default));
        Assert.Equal("HORA_RESERVADA", e.Codigo);
        await m.Club.ReservarAsync(m.Dueno, new(id, Utc(9, 30), "Luis"), default);
        Assert.Equal([Utc(8), Utc(9), Utc(10)], await m.Store.OcupadasAsync(id, Utc(0), Utc(23), default));

        await m.Club.GuardarFranjasAsync(m.Dueno, id, [new(1, "10:00", "13:00", 99m, true)], default);
        Assert.Equal(30m, Assert.Single(await m.Store.MisReservasAsync(m.Ana, default)).Precio);
        var lista = await m.Club.ReservasAsync(m.Dueno, Utc(0), Utc(23), default);
        Assert.Equal([("Ana", "APP"), ("Luis", "CLUB")], lista.Select(x => (x.Cliente, x.Origen)));
        await Assert.ThrowsAsync<NegocioException>(() => m.Club.EliminarPistaAsync(m.Dueno, id, default));
        await m.Club.CancelarReservaAsync(m.Dueno, reserva, default);
        Assert.Contains(m.Db.Notificaciones.ToList(), n => n.UsuarioId == m.Ana && n.Tipo == "reserva_cancelada");
    }
}
