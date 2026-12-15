using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Ligas;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class LigasServiceTests
{
    private static readonly string[] Roles = ["ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "JUGADOR", "TUTOR"];

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public LigasService Svc = null!;
        public EscuelaService Esc = null!;
        public Guid Ayto, EscA, EscB, AdminAyto, AdminA, AdminB, Coorg, Curioso;
        public short Rol(string c) => Db.Roles.Single(r => r.Codigo == c).Id;
    }

    private static Mundo Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new LigariaIaDbContext(o) };
        short id = 1;
        foreach (var c in Roles) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        m.Ayto = Org(m, "Ayuntamiento", OrganizacionTipo.Ayuntamiento);
        m.EscA = Org(m, "Escuela A", OrganizacionTipo.Escuela);
        m.EscB = Org(m, "Escuela B", OrganizacionTipo.Escuela);
        m.AdminAyto = Usr(m, "ayto@x.es"); m.AdminA = Usr(m, "a@x.es"); m.AdminB = Usr(m, "b@x.es");
        m.Coorg = Usr(m, "coorg@x.es"); m.Curioso = Usr(m, "curioso@x.es");
        m.Db.SaveChanges();
        Asig(m, m.AdminAyto, "ORGANIZADOR_LIGAS", m.Ayto, null);
        Asig(m, m.AdminA, "ADMIN_ESCUELAS", m.EscA, null);
        Asig(m, m.AdminB, "ADMIN_ESCUELAS", m.EscB, null);
        m.Db.SaveChanges();
        var acceso = new Acceso(m.Db);
        m.Svc = new LigasService(m.Db, acceso, TimeProvider.System);
        m.Esc = new EscuelaService(m.Db, acceso, TimeProvider.System);
        return m;
    }

    private static Guid Org(Mundo m, string n, OrganizacionTipo t) { var o = new Organizacion { Id = Guid.NewGuid(), Nombre = n, Tipo = t }; m.Db.Organizaciones.Add(o); return o.Id; }
    private static Guid Usr(Mundo m, string mail) { var u = new Usuario { Id = Guid.NewGuid(), Email = mail }; m.Db.Usuarios.Add(u); return u.Id; }
    private static void Asig(Mundo m, Guid u, string rol, Guid? org, Guid? comp) =>
        m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Rol(rol), OrganizacionId = org, CompeticionId = comp });

    private static CrearLigaRequest Liga(string nombre = "Liga municipal", string tipo = "MUNICIPAL", string vis = "PUBLICA", string? cat = null) =>
        new(nombre, "TENIS", tipo, null, null, vis, null, null, null, null, 6, 3, false, cat);

    private static async Task<Guid> LigaPublicada(Mundo m, CrearLigaRequest? req = null)
    {
        var id = await m.Svc.CrearLigaAsync(m.AdminAyto, m.Ayto, req ?? Liga(), default);
        await m.Svc.PublicarAsync(m.AdminAyto, id, default);
        return id;
    }

    private static async Task<Guid> Equipo(Mundo m, Guid admin, Guid org, string nombre = "Equipo", string? cat = null) =>
        (await m.Esc.CrearEquipoAsync(admin, org, new(nombre, "TENIS", cat), default)).Id;

    [Fact]
    public async Task Crear_liga_deja_categoria_general_y_la_organizadora_aceptada()
    {
        var m = Crear();
        var id = await m.Svc.CrearLigaAsync(m.AdminAyto, m.Ayto, Liga(), default);
        var cats = await m.Svc.CategoriasAsync(m.AdminAyto, id, default);
        Assert.Equal("General", Assert.Single(cats).Nombre);
        var l = Assert.Single(await m.Svc.MisLigasAsync(m.AdminAyto, null, default));
        Assert.Equal("borrador", l.Estado);
        Assert.Equal(6, l.JuegosPorSet);
    }

    [Fact]
    public async Task Un_entrenador_o_ajeno_no_crea_ligas()
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearLigaAsync(m.AdminA, m.Ayto, Liga(), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearLigaAsync(m.AdminAyto, m.Ayto, Liga("") , default));
    }

    [Fact]
    public async Task Solo_ven_la_liga_su_gente_y_las_escuelas_participantes()
    {
        var m = Crear();
        var id = await LigaPublicada(m);
        Assert.Empty(await m.Svc.MisLigasAsync(m.AdminA, null, default));
        var e = await Equipo(m, m.AdminA, m.EscA);
        Assert.Equal("pendiente", await m.Svc.InscribirAsync(m.AdminA, id, new(e, null), default));
        Assert.Single(await m.Svc.MisLigasAsync(m.AdminA, null, default));
        Assert.Empty(await m.Svc.MisLigasAsync(m.AdminB, null, default));
    }

    [Fact]
    public async Task Inscripcion_externa_queda_pendiente_y_el_organizador_la_acepta()
    {
        var m = Crear();
        var id = await LigaPublicada(m);
        var e = await Equipo(m, m.AdminA, m.EscA);
        await m.Svc.InscribirAsync(m.AdminA, id, new(e, null), default);
        var insc = Assert.Single(await m.Svc.InscripcionesLigaAsync(m.AdminAyto, id, default));
        Assert.Equal("pendiente", insc.Estado);
        await m.Svc.ResolverInscripcionAsync(m.AdminAyto, insc.InscripcionId, true, default);
        Assert.Equal("aceptada", Assert.Single(await m.Svc.InscripcionesEscuelaAsync(m.AdminA, m.EscA, default)).Estado);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ResolverInscripcionAsync(m.AdminAyto, insc.InscripcionId, false, default));
    }

    [Fact]
    public async Task Liga_privada_solo_admite_escuelas_invitadas_que_aceptan()
    {
        var m = Crear();
        var id = await LigaPublicada(m, Liga("Privada", "ENTRE_ESCUELAS", "PRIVADA"));
        var e = await Equipo(m, m.AdminA, m.EscA);
        var ex = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InscribirAsync(m.AdminA, id, new(e, null), default));
        Assert.Equal(403, ex.Status);

        await m.Svc.InvitarEscuelaAsync(m.AdminAyto, id, m.EscA, default);
        Assert.Single(await m.Svc.MisInvitacionesAsync(m.AdminA, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ResponderInvitacionAsync(m.AdminB, id, m.EscA, true, default));
        await m.Svc.ResponderInvitacionAsync(m.AdminA, id, m.EscA, true, default);
        Assert.Equal("aceptada", await m.Svc.InscribirAsync(m.AdminA, id, new(e, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.RetirarInvitacionAsync(m.AdminAyto, id, m.EscA, default));
    }

    [Fact]
    public async Task Inscripcion_valida_deporte_categoria_de_edad_y_duplicados()
    {
        var m = Crear();
        var id = await LigaPublicada(m, Liga(cat: "ALEVIN"));
        var infantil = await Equipo(m, m.AdminA, m.EscA, "Inf", "INFANTIL");
        var alevin = await Equipo(m, m.AdminA, m.EscA, "Ale", "ALEVIN");
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InscribirAsync(m.AdminA, id, new(infantil, null), default));
        await m.Svc.InscribirAsync(m.AdminA, id, new(alevin, null), default);
        var dup = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InscribirAsync(m.AdminA, id, new(alevin, null), default));
        Assert.Equal(409, dup.Status);
        var padel = (await m.Esc.CrearEquipoAsync(m.AdminA, m.EscA, new("Pad", "PADEL", "ALEVIN"), default)).Id;
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InscribirAsync(m.AdminA, id, new(padel, null), default));
    }

    [Fact]
    public async Task Hay_que_elegir_categoria_si_hay_varias_y_no_se_borra_la_ultima_ni_una_con_equipos()
    {
        var m = Crear();
        var id = await LigaPublicada(m);
        var e = await Equipo(m, m.AdminA, m.EscA);
        await m.Svc.CrearCategoriaAsync(m.AdminAyto, id, new("Sub-14", "MASCULINO", 10, 14, null), default);
        var ex = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.InscribirAsync(m.AdminAyto, id, new(e, null), default));
        Assert.Contains("categoría", ex.Message);
        var cats = await m.Svc.CategoriasAsync(m.AdminAyto, id, default);
        await m.Svc.InscribirAsync(m.AdminAyto, id, new(e, cats[0].CategoriaId), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarCategoriaAsync(m.AdminAyto, cats[0].CategoriaId, default));
        await m.Svc.EliminarCategoriaAsync(m.AdminAyto, cats[1].CategoriaId, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EliminarCategoriaAsync(m.AdminAyto, cats[0].CategoriaId, default));
    }

    [Fact]
    public async Task Co_organizador_por_cuenta_o_por_invitacion_y_puede_gestionar_la_liga()
    {
        var m = Crear();
        var id = await LigaPublicada(m);
        Assert.Equal("asignado", await m.Svc.AsignarOrganizadorAsync(m.AdminAyto, id, "coorg@x.es", default));
        Assert.Equal("invitado", await m.Svc.AsignarOrganizadorAsync(m.AdminAyto, id, "nuevo@x.es", default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AsignarOrganizadorAsync(m.AdminAyto, id, "nuevo@x.es", default));
        var lista = await m.Svc.OrganizadoresAsync(m.AdminAyto, id, default);
        Assert.Equal(2, lista.Count);
        Assert.Contains(lista, o => o.Pendiente && o.Email == "nuevo@x.es");
        // El co-organizador gestiona la liga pero no puede asignar otros organizadores.
        await m.Svc.FijarDesempateAsync(m.Coorg, id, ["ENFRENTAMIENTO", "DIF_SETS"], default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AsignarOrganizadorAsync(m.Coorg, id, "otro@x.es", default));
        await m.Svc.QuitarOrganizadorAsync(m.AdminAyto, id, m.Coorg, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.FijarDesempateAsync(m.Coorg, id, ["DIF_SETS"], default));
        await m.Svc.RetirarInvitacionOrganizadorAsync(m.AdminAyto, id, "nuevo@x.es", default);
    }

    [Fact]
    public async Task Desempate_y_marcador_se_validan()
    {
        var m = Crear();
        var id = await m.Svc.CrearLigaAsync(m.AdminAyto, m.Ayto, Liga(), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.FijarDesempateAsync(m.AdminAyto, id, ["DIF_SETS", "DIF_SETS"], default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.FijarDesempateAsync(m.AdminAyto, id, ["INVENTADO"], default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.ConfigurarMarcadorAsync(m.AdminAyto, id, new(7, 3, false), default));
        await m.Svc.ConfigurarMarcadorAsync(m.AdminAyto, id, new(9, 1, true), default);
        var l = Assert.Single(await m.Svc.MisLigasAsync(m.AdminAyto, null, default));
        Assert.False(l.SuperTiebreak); // un solo set no admite super tie-break
    }

    [Fact]
    public async Task Ligas_abiertas_solo_las_ve_quien_administra_una_escuela()
    {
        var m = Crear();
        await LigaPublicada(m);
        Assert.Single(await m.Svc.LigasAbiertasAsync(m.AdminA, default));
        Assert.Empty(await m.Svc.LigasAbiertasAsync(m.Curioso, default));
        Assert.Empty(await m.Svc.LigasAbiertasAsync(m.AdminAyto, default)); // organizador, sin rol de escuela
    }
}
