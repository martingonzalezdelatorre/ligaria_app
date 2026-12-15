using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Admin;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class AdminOrganizacionesTests
{
    private static (LigariaIaDbContext Db, AdminOrganizacionesService Svc, Guid Admin, Guid Otro, Guid Org) Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var db = new LigariaIaDbContext(o);
        short id = 1;
        foreach (var c in new[] { "ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS" }) db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        var org = new Organizacion { Id = Guid.NewGuid(), Nombre = "Escuela Sur", Tipo = OrganizacionTipo.Escuela, Ciudad = "Sevilla" };
        var admin = new Usuario { Id = Guid.NewGuid(), Email = "root@x.es" }; var otro = new Usuario { Id = Guid.NewGuid(), Email = "otro@x.es" };
        db.Organizaciones.Add(org); db.Usuarios.AddRange(admin, otro); db.SaveChanges();
        db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = admin.Id, RolId = 1 });
        db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = otro.Id, RolId = 2, OrganizacionId = org.Id });
        db.SaveChanges();
        return (db, new AdminOrganizacionesService(db, new Acceso(db), TimeProvider.System), admin.Id, otro.Id, org.Id);
    }

    [Fact]
    public async Task Solo_el_administrador_de_la_plataforma_lista_y_crea()
    {
        var (_, svc, admin, otro, _) = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => svc.ListarAsync(otro, default));
        await Assert.ThrowsAsync<NegocioException>(() => svc.CrearAsync(otro, new("X", "ESCUELA", null), default));
        var l = await svc.ListarAsync(admin, default);
        var e = Assert.Single(l);
        Assert.Equal(("Escuela Sur", "ESCUELA", "Sevilla", true, 1), (e.Nombre, e.Tipo, e.Ciudad, e.Activa, e.Administradores));
    }

    [Fact]
    public async Task Crear_valida_tipo_nombre_y_duplicados_por_tipo()
    {
        var (db, svc, admin, _, _) = Crear();
        var id = await svc.CrearAsync(admin, new("  Ayto. Norte ", "AYUNTAMIENTO", " Madrid "), default);
        var o = await db.Organizaciones.FindAsync(id);
        Assert.Equal(("Ayto. Norte", OrganizacionTipo.Ayuntamiento, "Madrid", true), (o!.Nombre, o.Tipo, o.Ciudad, o.Activa));
        Assert.Equal(["Ayto. Norte", "Escuela Sur"], (await svc.ListarAsync(admin, default)).Select(x => x.Nombre).ToList());
        Assert.Equal(0, (await svc.ListarAsync(admin, default)).First().Administradores);
        await Assert.ThrowsAsync<NegocioException>(() => svc.CrearAsync(admin, new("  ", "ESCUELA", null), default));
        await Assert.ThrowsAsync<NegocioException>(() => svc.CrearAsync(admin, new("Z", "NOEXISTE", null), default));
        var dup = await Assert.ThrowsAsync<NegocioException>(() => svc.CrearAsync(admin, new("escuela sur", "ESCUELA", null), default));
        Assert.Equal(409, dup.Status);
        await svc.CrearAsync(admin, new("Escuela Sur", "GRUPO_AMIGOS", null), default); // mismo nombre, otro tipo: permitido
    }
}
