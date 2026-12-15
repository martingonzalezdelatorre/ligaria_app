using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Presentacion;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class PresentacionServiceTests
{
    private static (LigariaIaDbContext Db, PresentacionService Svc, Guid Admin, Guid Otro) Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var db = new LigariaIaDbContext(o);
        db.Roles.Add(new Rol { Id = 1, Codigo = "ADMINISTRADOR", Nombre = "ADMINISTRADOR" });
        var admin = new Usuario { Id = Guid.NewGuid(), Email = "root@x.es" }; var otro = new Usuario { Id = Guid.NewGuid(), Email = "otro@x.es" };
        db.Usuarios.AddRange(admin, otro); db.SaveChanges();
        db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = admin.Id, RolId = 1 });
        db.SaveChanges();
        return (db, new PresentacionService(db, new Acceso(db), TimeProvider.System), admin.Id, otro.Id);
    }

    private static SolicitarPresentacionRequest Valida(string email = "ana@club.es") =>
        new("padel", "  Ana  ", email, true, " Club Sur ", " 600 000 000 ", " Quiero verlo ", "/software-ligas-padel/");

    [Fact]
    public async Task Guarda_la_solicitud_normalizada()
    {
        var (db, svc, _, _) = Crear();
        await svc.SolicitarAsync(Valida(" ANA@Club.ES "), default);
        var s = Assert.Single(db.SolicitudesPresentacion);
        Assert.Equal(("PADEL", "Ana", "ana@club.es", "Club Sur", "600 000 000", "Quiero verlo"), (s.Segmento, s.Nombre, s.Email, s.Entidad, s.Telefono, s.Mensaje));
        Assert.True(s.Consentimiento);
    }

    [Fact]
    public async Task Los_campos_opcionales_vacios_quedan_nulos_y_los_largos_se_recortan()
    {
        var (db, svc, _, _) = Crear();
        await svc.SolicitarAsync(Valida() with { Entidad = "  ", Telefono = null, Mensaje = new string('x', 2500) }, default);
        var s = Assert.Single(db.SolicitudesPresentacion);
        Assert.Null(s.Entidad); Assert.Null(s.Telefono);
        Assert.Equal(2000, s.Mensaje!.Length);
    }

    [Theory]
    [InlineData("GOLF", "Ana", "a@x.es", true)]
    [InlineData(null, "Ana", "a@x.es", true)]
    [InlineData("TENIS", " ", "a@x.es", true)]
    [InlineData("TENIS", "Ana", "no-es-correo", true)]
    [InlineData("TENIS", "Ana", "a@x.es", false)]
    public async Task Rechaza_datos_invalidos_y_la_falta_de_consentimiento(string? seg, string nom, string mail, bool ok)
    {
        var (db, svc, _, _) = Crear();
        var e = await Assert.ThrowsAsync<NegocioException>(() => svc.SolicitarAsync(new(seg, nom, mail, ok, null, null, null, null), default));
        Assert.Equal(400, e.Status);
        Assert.Empty(db.SolicitudesPresentacion);
    }

    [Fact]
    public async Task Como_mucho_tres_solicitudes_al_dia_por_correo()
    {
        var (db, svc, _, _) = Crear();
        for (var i = 0; i < 3; i++) await svc.SolicitarAsync(Valida(), default);
        var e = await Assert.ThrowsAsync<NegocioException>(() => svc.SolicitarAsync(Valida(), default));
        Assert.Equal((429, "DEMASIADAS_SOLICITUDES"), (e.Status, e.Codigo));
        await svc.SolicitarAsync(Valida("otra@club.es"), default); // otro correo sí puede
        Assert.Equal(4, db.SolicitudesPresentacion.Count());
    }

    [Fact]
    public async Task Las_solicitudes_de_hace_mas_de_un_dia_no_cuentan()
    {
        var (db, svc, _, _) = Crear();
        for (var i = 0; i < 3; i++)
            db.SolicitudesPresentacion.Add(new SolicitudPresentacion { Id = Guid.NewGuid(), CreadoEn = DateTimeOffset.UtcNow.AddDays(-2), Segmento = "TENIS", Nombre = "Ana", Email = "ana@club.es", Consentimiento = true });
        db.SaveChanges();
        await svc.SolicitarAsync(Valida(), default);
        Assert.Equal(4, db.SolicitudesPresentacion.Count());
    }

    [Fact]
    public async Task Solo_el_administrador_las_lista_la_mas_reciente_primero()
    {
        var (_, svc, admin, otro) = Crear();
        await svc.SolicitarAsync(Valida("a@club.es"), default);
        await svc.SolicitarAsync(Valida("b@club.es"), default);
        await Assert.ThrowsAsync<NegocioException>(() => svc.ListarAsync(otro, default));
        var l = await svc.ListarAsync(admin, default);
        Assert.Equal(2, l.Count);
        Assert.Equal("b@club.es", l[0].Email);
    }
}
