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
    public async Task Editar_equipo_cambia_nombre_y_categoria_y_no_admite_nombre_repetido()
    {
        var m = Crear();
        var a = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("Alevín A", "TENIS", "ALEVIN"), default);
        await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("Infantil", "TENIS", "INFANTIL"), default);

        var editado = await m.Svc.ActualizarEquipoAsync(m.Admin, a.Id, new("Alevín B", "CADETE"), default);
        Assert.Equal("Alevín B", editado.Nombre);
        Assert.Equal("CADETE", editado.Categoria);

        // Categoría nula: solo cambia el nombre.
        var soloNombre = await m.Svc.ActualizarEquipoAsync(m.Admin, a.Id, new("Alevín C", null), default);
        Assert.Equal("CADETE", soloNombre.Categoria);

        var dup = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarEquipoAsync(m.Admin, a.Id, new("Infantil", null), default));
        Assert.Equal(409, dup.Status);
        // Conservar su propio nombre no es duplicado.
        await m.Svc.ActualizarEquipoAsync(m.Admin, a.Id, new("Alevín C", "CADETE"), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarEquipoAsync(m.Admin, a.Id, new("  ", null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarEquipoAsync(m.Admin, a.Id, new("X", "NOEXISTE"), default));
    }

    [Fact]
    public async Task Equipo_inscrito_en_una_liga_no_cambia_de_categoria_pero_si_de_nombre()
    {
        var m = Crear();
        var e = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("E", "TENIS", "ALEVIN"), default);
        m.Db.Inscripciones.Add(new Inscripcion { Id = Guid.NewGuid(), CategoriaId = Guid.NewGuid(), EquipoId = e.Id });
        await m.Db.SaveChangesAsync();

        var ex = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ActualizarEquipoAsync(m.Admin, e.Id, new("E", "INFANTIL"), default));
        Assert.Equal("EQUIPO_EN_LIGA", ex.Codigo);
        var r = await m.Svc.ActualizarEquipoAsync(m.Admin, e.Id, new("Nuevo nombre", "ALEVIN"), default);
        Assert.Equal("Nuevo nombre", r.Nombre);
    }

    [Fact]
    public async Task Eliminar_equipo_solo_si_no_esta_en_ninguna_liga_y_limpia_su_plantilla()
    {
        var m = Crear();
        var libre = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("Libre", "TENIS", null), default);
        var enLiga = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("En liga", "TENIS", null), default);
        var j = await m.Svc.CrearJugadorAsync(m.Admin, m.Org, new("Ana", "Pérez", new DateOnly(2012, 5, 1)), default);
        await m.Svc.AnadirJugadorAsync(m.Admin, libre.Id, j.Id, default);
        await m.Svc.AsignarEntrenadorAsync(m.Admin, libre.Id, m.Entrenador, default);
        m.Db.Inscripciones.Add(new Inscripcion { Id = Guid.NewGuid(), CategoriaId = Guid.NewGuid(), EquipoId = enLiga.Id });
        await m.Db.SaveChangesAsync();

        var ex = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarEquipoAsync(m.Admin, enLiga.Id, default));
        Assert.Equal(409, ex.Status);
        Assert.Equal("EQUIPO_EN_LIGA", ex.Codigo);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarEquipoAsync(m.Ajeno, libre.Id, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarEquipoAsync(m.Entrenador, libre.Id, default));

        await m.Svc.EliminarEquipoAsync(m.Admin, libre.Id, default);
        Assert.Equal(["En liga"], (await m.Svc.EquiposAsync(m.Admin, m.Org, default)).Select(x => x.Nombre));
        Assert.Empty(m.Db.EquiposMiembros.Where(x => x.EquipoId == libre.Id));
        Assert.Empty(m.Db.EntrenadoresEquipo.Where(x => x.EquipoId == libre.Id));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarEquipoAsync(m.Admin, libre.Id, default));
    }

    [Fact]
    public async Task Quitar_jugador_y_entrenador_del_equipo()
    {
        var m = Crear();
        var e = await m.Svc.CrearEquipoAsync(m.Admin, m.Org, new("E", "TENIS", null), default);
        var j = await m.Svc.CrearJugadorAsync(m.Admin, m.Org, new("Ana", "Pérez", new DateOnly(2012, 5, 1)), default);
        await m.Svc.AnadirJugadorAsync(m.Admin, e.Id, j.Id, default);
        await m.Svc.AsignarEntrenadorAsync(m.Admin, e.Id, m.Entrenador, default);
        Assert.Equal(m.Entrenador, (await m.Svc.EntrenadoresAsync(m.Admin, e.Id, default)).Single().UsuarioId);

        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.QuitarJugadorAsync(m.Ajeno, e.Id, j.Id, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.QuitarEntrenadorAsync(m.Entrenador, e.Id, m.Entrenador, default));

        await m.Svc.QuitarJugadorAsync(m.Admin, e.Id, j.Id, default);
        Assert.Empty(await m.Svc.PlantillaAsync(m.Admin, e.Id, default));
        var noEsta = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.QuitarJugadorAsync(m.Admin, e.Id, j.Id, default));
        Assert.Equal(404, noEsta.Status);

        await m.Svc.QuitarEntrenadorAsync(m.Admin, e.Id, m.Entrenador, default);
        Assert.Empty(await m.Svc.EntrenadoresAsync(m.Admin, e.Id, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.QuitarEntrenadorAsync(m.Admin, e.Id, m.Entrenador, default));
    }

    [Fact]
    public async Task Superadmin_puede_todo_en_cualquier_organizacion()
    {
        var m = Crear();
        await m.Svc.CrearEquipoAsync(m.Superadmin, m.Org, new("E", "TENIS", null), default);
        Assert.Single(await m.Svc.EquiposAsync(m.Superadmin, m.Org, default));
    }
}
