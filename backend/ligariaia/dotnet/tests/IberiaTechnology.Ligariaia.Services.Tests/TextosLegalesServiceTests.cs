using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.TextosLegales;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class TextosLegalesServiceTests
{
    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public TextosLegalesService Svc = null!;
        public Guid EscA, EscB, AdminA, AdminB, Madre, Ajena, Hijo;
    }

    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new LigariaIaDbContext(o) };
        short id = 1;
        foreach (var c in new[] { "ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "TUTOR" }) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        m.EscA = Guid.NewGuid(); m.EscB = Guid.NewGuid();
        m.Db.Organizaciones.Add(new Organizacion { Id = m.EscA, Nombre = "A", Tipo = OrganizacionTipo.Escuela });
        m.Db.Organizaciones.Add(new Organizacion { Id = m.EscB, Nombre = "B", Tipo = OrganizacionTipo.Escuela });
        Guid U(string mail) { var u = new Usuario { Id = Guid.NewGuid(), Email = mail, Nombre = mail }; m.Db.Usuarios.Add(u); return u.Id; }
        m.AdminA = U("a@x.es"); m.AdminB = U("b@x.es"); m.Madre = U("madre@x.es"); m.Ajena = U("ajena@x.es");
        m.Db.SaveChanges();
        void Asig(Guid u, string rol, Guid org) => m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Db.Roles.Single(r => r.Codigo == rol).Id, OrganizacionId = org });
        Asig(m.AdminA, "ADMIN_ESCUELAS", m.EscA); Asig(m.AdminB, "ADMIN_ESCUELAS", m.EscB); Asig(m.Madre, "TUTOR", m.EscA);
        m.Hijo = Guid.NewGuid();
        m.Db.Jugadores.Add(new Jugador { Id = m.Hijo, OrganizacionId = m.EscA, Nombre = "Pablo", Apellidos = "García", FechaNacimiento = new DateOnly(2016, 4, 4) });
        m.Db.SaveChanges();
        m.Db.TutoresJugador.Add(new TutorJugador { TutorUsuarioId = m.Madre, JugadorId = m.Hijo });
        await m.Db.SaveChangesAsync();
        m.Svc = new TextosLegalesService(m.Db, new Acceso(m.Db), TimeProvider.System);
        return m;
    }

    private static GuardarTextoLegalRequest Req(string contenido = "Autorizo…", string proceso = "ALTA_JUGADOR", bool activo = true) =>
        new("Consentimiento", contenido, proceso, activo);

    [Fact]
    public async Task Cada_escuela_define_y_ve_solo_sus_textos()
    {
        var m = await Crear();
        var t = await m.Svc.CrearAsync(m.AdminA, m.EscA, Req(), default);
        Assert.Equal(1, t.Version);
        Assert.Single(await m.Svc.ListarAsync(m.AdminA, m.EscA, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ListarAsync(m.AdminB, m.EscA, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearAsync(m.Madre, m.EscA, Req(), default));
        Assert.Empty(await m.Svc.ListarAsync(m.AdminB, m.EscB, default));
    }

    [Fact]
    public async Task Se_pueden_tener_varios_textos_y_el_proceso_se_valida()
    {
        var m = await Crear();
        foreach (var p in TextoLegal.Procesos) await m.Svc.CrearAsync(m.AdminA, m.EscA, Req(proceso: p), default);
        Assert.Equal(4, (await m.Svc.ListarAsync(m.AdminA, m.EscA, default)).Count);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearAsync(m.AdminA, m.EscA, Req(proceso: "OTRO"), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearAsync(m.AdminA, m.EscA, Req(contenido: " "), default));
    }

    [Fact]
    public async Task Los_inactivos_no_llegan_a_los_tutores_y_se_filtra_por_proceso()
    {
        var m = await Crear();
        var a = await m.Svc.CrearAsync(m.AdminA, m.EscA, Req(proceso: "ALTA_JUGADOR"), default);
        await m.Svc.CrearAsync(m.AdminA, m.EscA, Req(proceso: "USO_IMAGEN"), default);
        await m.Svc.CrearAsync(m.AdminA, m.EscA, Req(proceso: "INSCRIPCION_LIGA", activo: false), default);
        Assert.Equal(2, (await m.Svc.PendientesAsync(m.Madre, null, null, default)).Count);
        Assert.Equal(a.Id, (await m.Svc.PendientesAsync(m.Madre, null, "ALTA_JUGADOR", default)).Single().TextoLegalId);
        Assert.Equal(2, (await m.Svc.VigentesAsync(m.Madre, m.EscA, null, default)).Count);
        await m.Svc.CambiarActivoAsync(m.AdminA, a.Id, false, default);
        Assert.Single(await m.Svc.PendientesAsync(m.Madre, null, null, default));
        Assert.Empty(await m.Svc.PendientesAsync(m.Ajena, null, null, default));
    }

    [Fact]
    public async Task Editar_un_texto_firmado_crea_version_y_vuelve_a_aparecer_pendiente()
    {
        var m = await Crear();
        var t = await m.Svc.CrearAsync(m.AdminA, m.EscA, Req("v1"), default);
        await m.Svc.AceptarAsync(m.Madre, m.Hijo, t.Id, 1, default);
        Assert.Empty(await m.Svc.PendientesAsync(m.Madre, null, null, default));

        // Cambiar solo el proceso o el estado no es una versión nueva.
        await m.Svc.ActualizarAsync(m.AdminA, t.Id, Req("v1", "USO_IMAGEN"), default);
        Assert.Empty(await m.Svc.PendientesAsync(m.Madre, null, null, default));

        var nuevo = await m.Svc.ActualizarAsync(m.AdminA, t.Id, Req("v2", "USO_IMAGEN"), default);
        Assert.Equal(2, nuevo.Version);
        var p = (await m.Svc.PendientesAsync(m.Madre, null, null, default)).Single();
        Assert.Equal(2, p.Version);
        Assert.True(p.EsNuevaVersion);
        Assert.Equal("v2", p.Contenido);
        Assert.Equal(2, (await m.Svc.VersionesAsync(m.AdminA, t.Id, default)).Count);

        await m.Svc.AceptarAsync(m.Madre, m.Hijo, t.Id, 2, default);
        Assert.Empty(await m.Svc.PendientesAsync(m.Madre, null, null, default));
        Assert.Equal(2, db(m).AceptacionesTextoLegal.Count()); // se conserva la prueba de la versión 1
    }

    [Fact]
    public async Task Solo_el_tutor_acepta_y_solo_la_version_vigente()
    {
        var m = await Crear();
        var t = await m.Svc.CrearAsync(m.AdminA, m.EscA, Req("v1"), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AceptarAsync(m.Ajena, m.Hijo, t.Id, 1, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AceptarAsync(m.AdminA, m.Hijo, t.Id, 1, default));
        await m.Svc.ActualizarAsync(m.AdminA, t.Id, Req("v2"), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AceptarAsync(m.Madre, m.Hijo, t.Id, 1, default));
        await m.Svc.AceptarAsync(m.Madre, m.Hijo, t.Id, 2, default);
        await m.Svc.AceptarAsync(m.Madre, m.Hijo, t.Id, 2, default); // idempotente
        Assert.Single(db(m).AceptacionesTextoLegal);
    }

    [Fact]
    public async Task Un_texto_ya_aceptado_no_se_borra_pero_uno_sin_firmas_si()
    {
        var m = await Crear();
        var a = await m.Svc.CrearAsync(m.AdminA, m.EscA, Req(), default);
        var b = await m.Svc.CrearAsync(m.AdminA, m.EscA, Req(proceso: "USO_IMAGEN"), default);
        await m.Svc.AceptarAsync(m.Madre, m.Hijo, a.Id, 1, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarAsync(m.AdminA, a.Id, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarAsync(m.AdminB, b.Id, default));
        await m.Svc.EliminarAsync(m.AdminA, b.Id, default);
        Assert.Single(await m.Svc.ListarAsync(m.AdminA, m.EscA, default));
        Assert.Equal(1, (await m.Svc.ListarAsync(m.AdminA, m.EscA, default)).Single().Aceptaciones);
    }

    private static LigariaIaDbContext db(Mundo m) => m.Db;
}
