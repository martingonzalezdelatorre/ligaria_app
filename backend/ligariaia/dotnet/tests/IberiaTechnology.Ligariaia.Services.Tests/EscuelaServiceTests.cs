using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class EscuelaServiceTests
{
    private static readonly string[] Roles = ["ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "JUGADOR", "TUTOR"];

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public EscuelaService Svc = null!;
        public Guid Org, OtraOrg, Admin, Entrenador, Ajeno, Superadmin;
        public short Rol(string cod) => Db.Roles.Single(r => r.Codigo == cod).Id;
    }

    private static Mundo Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new LigariaIaDbContext(o) };
        short id = 1;
        foreach (var c in Roles) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        m.Org = Guid.NewGuid(); m.OtraOrg = Guid.NewGuid();
        m.Db.Organizaciones.AddRange(
            new Organizacion { Id = m.Org, Nombre = "Escuela A", Tipo = OrganizacionTipo.Escuela },
            new Organizacion { Id = m.OtraOrg, Nombre = "Escuela B", Tipo = OrganizacionTipo.Escuela });
        m.Admin = Usuario(m, "admin@a.es"); m.Entrenador = Usuario(m, "ent@a.es");
        m.Ajeno = Usuario(m, "x@b.es"); m.Superadmin = Usuario(m, "root@x.es");
        m.Db.SaveChanges();
        Asignar(m, m.Admin, "ADMIN_ESCUELAS", m.Org);
        Asignar(m, m.Entrenador, "ENTRENADOR", m.Org);
        Asignar(m, m.Ajeno, "ADMIN_ESCUELAS", m.OtraOrg);
        Asignar(m, m.Superadmin, "ADMINISTRADOR", null);
        m.Db.SaveChanges();
        m.Svc = new EscuelaService(m.Db, new Acceso(m.Db), TimeProvider.System);
        return m;
    }

    private static Guid Usuario(Mundo m, string mail)
    {
        var u = new Usuario { Id = Guid.NewGuid(), Email = mail };
        m.Db.Usuarios.Add(u);
        return u.Id;
    }

    private static void Asignar(Mundo m, Guid u, string rol, Guid? org) =>
        m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Rol(rol), OrganizacionId = org });

    [Fact]
    public async Task Admin_de_escuela_crea_y_lista_jugadores_de_su_organizacion()
    {
        var m = Crear();
        await m.Svc.CrearJugadorAsync(m.Admin, m.Org, new("Ana", "Pérez", new DateOnly(2012, 5, 1)), default);
        var lista = await m.Svc.JugadoresAsync(m.Admin, m.Org, default);
        Assert.Single(lista);
        Assert.Equal("Pérez", lista[0].Apellidos);
    }

    [Fact]
    public async Task Admin_de_otra_escuela_no_puede_ver_ni_crear()
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearJugadorAsync(m.Ajeno, m.Org, new("Ana", null, new DateOnly(2012, 5, 1)), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.JugadoresAsync(m.Ajeno, m.Org, default));
    }

    [Fact]
    public async Task Entrenador_no_administra_personas()
    {
        var m = Crear();
        var ex = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearJugadorAsync(m.Entrenador, m.Org, new("Ana", null, new DateOnly(2012, 5, 1)), default));
        Assert.Equal(403, ex.Status);
    }

    [Fact]
    public async Task Equipo_duplicado_da_409_y_categoria_invalida_400()
    {
        var m = Crear();
        await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("Alevín A", "TENIS", "ALEVIN"), default);
        var dup = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("Alevín A", "TENIS", null), default));
        Assert.Equal(409, dup.Status);
        var mala = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("B", "TENIS", "NOEXISTE"), default));
        Assert.Equal(400, mala.Status);
    }

    [Fact]
    public async Task Categoria_solo_se_fija_una_vez()
    {
        var m = Crear();
        var e = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("Sin cat", "PADEL", null), default);
        await m.Svc.AsignarCategoriaAsync(m.Admin, e.Id, "INFANTIL", default);
        await m.Svc.AsignarCategoriaAsync(m.Admin, e.Id, "CADETE", default);
        Assert.Equal("INFANTIL", (await m.Svc.EquiposAsync(m.Admin, m.Org, default)).Single().Categoria);
    }

    [Fact]
    public async Task Jugador_de_otra_organizacion_no_entra_en_el_equipo()
    {
        var m = Crear();
        var e = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("E", "TENIS", null), default);
        var ajeno = await m.Svc.CrearJugadorAsync(m.Ajeno, m.OtraOrg, new("Luis", "Gil", new DateOnly(2010, 1, 1)), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirJugadorAsync(m.Admin, e.Id, ajeno.Id, default));
        var propio = await m.Svc.CrearJugadorAsync(m.Admin, m.Org, new("Ana", "Pérez", new DateOnly(2012, 5, 1)), default);
        await m.Svc.AnadirJugadorAsync(m.Admin, e.Id, propio.Id, default);
        var dup = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirJugadorAsync(m.Admin, e.Id, propio.Id, default));
        Assert.Equal(409, dup.Status);
        Assert.Single(await m.Svc.PlantillaAsync(m.Admin, e.Id, default));
    }

    [Fact]
    public async Task Plantilla_la_ven_el_entrenador_asignado_y_no_un_ajeno()
    {
        var m = Crear();
        var e = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("E", "TENIS", null), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.PlantillaAsync(m.Entrenador, e.Id, default));
        await m.Svc.AsignarEntrenadorAsync(m.Admin, e.Id, m.Entrenador, default);
        await m.Svc.PlantillaAsync(m.Entrenador, e.Id, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.PlantillaAsync(m.Ajeno, e.Id, default));
    }

    [Fact]
    public async Task Solo_se_asigna_como_entrenador_a_quien_lo_es_en_la_organizacion()
    {
        var m = Crear();
        var e = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("E", "TENIS", null), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AsignarEntrenadorAsync(m.Admin, e.Id, m.Ajeno, default));
    }

    [Fact]
    public async Task Invitar_a_correo_existente_aplica_el_rol_al_momento()
    {
        var m = Crear();
        await m.Svc.InvitarAsync(m.Admin, m.Org, new("x@b.es", "ENTRENADOR", null), default);
        var usuarios = await m.Svc.UsuariosAsync(m.Admin, m.Org, default);
        Assert.Contains(usuarios, u => u.Email == "x@b.es" && u.Rol == "ENTRENADOR");
        Assert.True(await m.Svc.TieneInvitacionEntrenadorAsync(m.Admin, m.Org, default));
    }

    [Fact]
    public async Task Invitar_exige_permiso_y_no_permite_administrador()
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InvitarAsync(m.Entrenador, m.Org, new("n@n.es", "ENTRENADOR", null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InvitarAsync(m.Admin, m.Org, new("n@n.es", "ADMINISTRADOR", null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InvitarAsync(m.Admin, m.Org, new("no-es-correo", "ENTRENADOR", null), default));
    }

    [Fact]
    public async Task Superadmin_puede_todo_en_cualquier_organizacion()
    {
        var m = Crear();
        await m.Svc.CrearEquipoAsync(m.Superadmin, m.Org, new("E", "TENIS", null), default);
        Assert.Single(await m.Svc.EquiposAsync(m.Superadmin, m.Org, default));
    }
}
