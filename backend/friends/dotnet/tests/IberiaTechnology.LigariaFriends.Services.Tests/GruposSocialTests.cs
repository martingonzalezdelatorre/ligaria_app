using Xunit;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Grupos;
using IberiaTechnology.LigariaFriends.Services.Application.Perfil;
using IberiaTechnology.LigariaFriends.Services.Application.Social;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Tests;

public class GruposSocialTests
{
    private sealed class FakeInvitaciones : IInvitacionGrupoNotifier
    {
        public bool Falla { get; set; }
        public List<(string Destino, string Grupo, string Invitador, string Enlace)> Enviadas { get; } = [];
        public Task EnviarAsync(string destino, string grupo, string invitador, string enlace, CancellationToken ct)
        {
            if (Falla) throw new InvalidOperationException("SMTP");
            Enviadas.Add((destino, grupo, invitador, enlace)); return Task.CompletedTask;
        }
    }

    private sealed class Mundo
    {
        public FriendsCtx Db = null!;
        public GruposService Grupos = null!; public SocialService Social = null!; public PerfilService Perfil = null!;
        public FakeInvitaciones Mail = null!;
        public Guid Ana, Beto, Carla, Dani;   // Dani: no buscable
        public Guid Grupo;
    }
    private sealed class FriendsCtx(DbContextOptions<LigariaFriendsDbContext> o) : LigariaFriendsDbContext(o);

    private static Guid Usr(Mundo m, string nombre, string? apellidos = null, string? provincia = null, string? localidad = null, bool buscable = true, string? tel = null, bool telVisible = false, string? apodo = null)
    {
        var u = new Usuario { Id = Guid.NewGuid(), Email = nombre.ToLower() + "@x.es", Nombre = nombre, Apellidos = apellidos, Provincia = provincia, Localidad = localidad, Buscable = buscable, Telefono = tel, TelefonoVisible = telVisible, Apodo = apodo };
        m.Db.Usuarios.Add(u); return u.Id;
    }

    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new FriendsCtx(o), Mail = new FakeInvitaciones() };
        m.Ana = Usr(m, "Ana", "López", "Madrid", "Getafe", tel: "600123123", telVisible: true);
        m.Beto = Usr(m, "Beto", "Ruiz", "Madrid", "Leganés");
        m.Carla = Usr(m, "Carla", "Gil", "Valencia", "Gandía", apodo: "Carlita");
        m.Dani = Usr(m, "Dani", "Mora", "Madrid", "Getafe", buscable: false);
        await m.Db.SaveChangesAsync();
        m.Grupos = new GruposService(m.Db, m.Mail, TimeProvider.System);
        m.Social = new SocialService(m.Db, TimeProvider.System);
        m.Perfil = new PerfilService(m.Db);
        m.Grupo = await m.Grupos.CrearAsync(m.Ana, new("Pádel del viernes", "Entre amigos"), default);
        return m;
    }

    // ───────── Grupos ─────────
    [Fact]
    public async Task Crear_un_grupo_te_hace_administrador_y_creador_con_un_codigo_de_10_caracteres()
    {
        var m = await Crear();
        var g = Assert.Single(await m.Grupos.MisGruposAsync(m.Ana, default));
        Assert.Equal(("Pádel del viernes", "Entre amigos", "ADMIN", 1), (g.Nombre, g.Descripcion, g.Rol, g.Miembros));
        Assert.Matches("^[0-9A-F]{10}$", g.CodigoInvitacion);
        Assert.True((await m.Grupos.MiembrosAsync(m.Ana, m.Grupo, default)).Single().EsCreador);
        Assert.Empty(await m.Grupos.MisGruposAsync(m.Beto, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.CrearAsync(m.Ana, new("x", null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.CrearAsync(m.Ana, new(new string('x', 61), null), default));
    }

    [Fact]
    public async Task Unirse_con_codigo_hace_miembro_y_el_invitador_o_el_creador_te_tiene_de_amigo()
    {
        var m = await Crear();
        var cod = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.UnirseAsync(m.Beto, new(cod.ToLower(), null), default);               // minúsculas valen
        Assert.Equal("MIEMBRO", (await m.Grupos.MisGruposAsync(m.Beto, default)).Single().Rol);
        Assert.Equal(m.Beto, Assert.Single(await m.Grupos.ContactosAsync(m.Ana, default)).Id); // el creador lo tiene de amigo
        Assert.Empty(await m.Grupos.ContactosAsync(m.Beto, default));                         // la amistad es dirigida
        await m.Grupos.UnirseAsync(m.Carla, new(cod, m.Beto), default);                       // invitada por Beto
        Assert.Equal(m.Carla, Assert.Single(await m.Grupos.ContactosAsync(m.Beto, default)).Id);
        await m.Grupos.UnirseAsync(m.Carla, new(cod, m.Dani), default);                       // repetir no duplica ni crea amistades nuevas
        Assert.Equal(3, (await m.Grupos.MiembrosAsync(m.Ana, m.Grupo, default)).Count);
        Assert.Empty(await m.Grupos.ContactosAsync(m.Dani, default));                         // Dani no es miembro: no cuenta como invitador
        Assert.Equal(404, (await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.UnirseAsync(m.Beto, new("NOEXISTE00", null), default))).Status);
    }

    [Fact]
    public async Task Solo_un_administrador_regenera_el_codigo_y_el_anterior_deja_de_valer()
    {
        var m = await Crear();
        var viejo = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.UnirseAsync(m.Beto, new(viejo, null), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.RegenerarCodigoAsync(m.Beto, m.Grupo, default));
        var nuevo = await m.Grupos.RegenerarCodigoAsync(m.Ana, m.Grupo, default);
        Assert.NotEqual(viejo, nuevo);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.UnirseAsync(m.Carla, new(viejo, null), default));
        await m.Grupos.UnirseAsync(m.Carla, new(nuevo, null), default);
    }

    [Fact]
    public async Task Roles_el_grupo_conserva_un_administrador_y_el_creador_es_intocable()
    {
        var m = await Crear();
        var cod = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.UnirseAsync(m.Beto, new(cod, null), default); await m.Grupos.UnirseAsync(m.Carla, new(cod, null), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.CambiarAdminAsync(m.Beto, m.Grupo, m.Carla, true, default)); // un miembro no nombra
        await m.Grupos.CambiarAdminAsync(m.Ana, m.Grupo, m.Beto, true, default);
        Assert.Equal(new[] { "Ana", "Beto" }, (await m.Grupos.MiembrosAsync(m.Ana, m.Grupo, default)).Where(x => x.EsAdmin).Select(x => x.Nombre.Split(' ')[0]).Order().ToArray());
        Assert.Equal("CREADOR_INTOCABLE", (await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.CambiarAdminAsync(m.Beto, m.Grupo, m.Ana, false, default))).Codigo);
        Assert.Equal("CREADOR_INTOCABLE", (await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.ExpulsarAsync(m.Beto, m.Grupo, m.Ana, default))).Codigo);
        await m.Grupos.CambiarAdminAsync(m.Ana, m.Grupo, m.Beto, false, default);
        // Ana (única admin) no puede irse; con otro admin sí.
        Assert.Equal("ULTIMO_ADMIN", (await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.SalirAsync(m.Ana, m.Grupo, default))).Codigo);
        await m.Grupos.CambiarAdminAsync(m.Ana, m.Grupo, m.Beto, true, default);
        await m.Grupos.SalirAsync(m.Ana, m.Grupo, default);
        Assert.DoesNotContain(await m.Grupos.MisGruposAsync(m.Ana, default), g => g.Id == m.Grupo);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.MiembrosAsync(m.Ana, m.Grupo, default)); // ya no es miembro
    }

    [Fact]
    public async Task Expulsar_y_eliminar_el_grupo()
    {
        var m = await Crear();
        var cod = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.UnirseAsync(m.Beto, new(cod, null), default); await m.Grupos.UnirseAsync(m.Carla, new(cod, null), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.ExpulsarAsync(m.Beto, m.Grupo, m.Carla, default));
        await m.Grupos.ExpulsarAsync(m.Ana, m.Grupo, m.Carla, default);
        Assert.Equal(2, (await m.Grupos.MiembrosAsync(m.Ana, m.Grupo, default)).Count);
        await m.Grupos.CambiarAdminAsync(m.Ana, m.Grupo, m.Beto, true, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.EliminarAsync(m.Beto, m.Grupo, default)); // admin pero no creador
        await m.Grupos.EliminarAsync(m.Ana, m.Grupo, default);
        Assert.Empty(await m.Db.Grupos.ToListAsync()); Assert.Empty(await m.Db.GruposMiembros.ToListAsync());
    }

    [Fact]
    public async Task Anadir_un_amigo_al_grupo_exige_ser_admin_y_que_sea_tu_amigo()
    {
        var m = await Crear();
        var cod = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.UnirseAsync(m.Beto, new(cod, null), default);
        await m.Social.AnadirAmigoAsync(m.Ana, m.Carla, default); // Carla es buscable
        await m.Grupos.AnadirContactoAGrupoAsync(m.Ana, m.Grupo, m.Carla, default);
        Assert.Equal(3, (await m.Grupos.MiembrosAsync(m.Ana, m.Grupo, default)).Count);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.AnadirContactoAGrupoAsync(m.Ana, m.Grupo, m.Dani, default));      // no es amigo
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.AnadirContactoAGrupoAsync(m.Beto, m.Grupo, m.Carla, default));    // no es admin
    }

    [Fact]
    public async Task Jugadores_posibles_son_yo_mis_amigos_y_los_miembros_de_mis_grupos_sin_repetir()
    {
        var m = await Crear();
        var cod = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.UnirseAsync(m.Beto, new(cod, null), default);
        await m.Social.AnadirAmigoAsync(m.Beto, m.Carla, default);
        var l = await m.Grupos.JugadoresPosiblesAsync(m.Beto, default);
        Assert.Equal(new[] { "Ana López", "Carlita" }, l.Skip(1).Select(x => x.Nombre).Order().ToArray());
        Assert.True(l[0].EsYo); Assert.Equal(3, l.Count);
    }

    [Fact]
    public async Task Invitar_por_email_valida_envia_el_enlace_con_codigo_y_quien_invita()
    {
        var m = await Crear();
        var cod = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.InvitarPorEmailAsync(m.Ana, m.Grupo, new(" NUEVO@x.es ", "https://friends.ligaria.es/app/"), default);
        var e = Assert.Single(m.Mail.Enviadas);
        Assert.Equal(("nuevo@x.es", "Pádel del viernes", "Ana López", $"https://friends.ligaria.es/app/?codigo={cod}&por={m.Ana}"), e);
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.InvitarPorEmailAsync(m.Ana, m.Grupo, new("no-correo", "https://x.es"), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.InvitarPorEmailAsync(m.Ana, m.Grupo, new("a@x.es", "javascript:alert(1)"), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.InvitarPorEmailAsync(m.Beto, m.Grupo, new("a@x.es", "https://x.es"), default)); // no es miembro
        m.Mail.Falla = true;
        Assert.Equal(502, (await Assert.ThrowsAsync<NegocioException>(() => m.Grupos.InvitarPorEmailAsync(m.Ana, m.Grupo, new("a@x.es", "https://x.es"), default))).Status);
    }

    // ───────── Búsqueda y amigos ─────────
    [Fact]
    public async Task Buscar_solo_encuentra_a_quien_es_buscable_y_filtra_por_texto_provincia_y_localidad()
    {
        var m = await Crear();
        var todos = await m.Social.BuscarAsync(m.Beto, null, null, null, 50, default);
        Assert.Equal(new[] { "Ana López", "Carlita" }, todos.Select(x => x.Nombre).ToArray()); // sin Dani (no buscable) ni yo
        Assert.Equal("Carlita", Assert.Single(await m.Social.BuscarAsync(m.Beto, "CARL", null, null, 50, default)).Nombre);
        Assert.Equal("Carlita", Assert.Single(await m.Social.BuscarAsync(m.Beto, "gil", null, null, 50, default)).Nombre); // por apellido, no solo por apodo
        Assert.Equal("Ana López", Assert.Single(await m.Social.BuscarAsync(m.Beto, null, " madrid ", null, 50, default)).Nombre);
        Assert.Equal("Ana López", Assert.Single(await m.Social.BuscarAsync(m.Beto, null, null, "get", 50, default)).Nombre);
        Assert.Empty(await m.Social.BuscarAsync(m.Beto, "zzz", null, null, 50, default));
        Assert.Single(await m.Social.BuscarAsync(m.Beto, null, null, null, 1, default));
    }

    [Fact]
    public async Task Los_amigos_y_companeros_de_grupo_salen_primero_y_marcados()
    {
        var m = await Crear();
        var cod = (await m.Grupos.MisGruposAsync(m.Ana, default)).Single().CodigoInvitacion;
        await m.Grupos.UnirseAsync(m.Beto, new(cod, null), default);
        var r = await m.Social.BuscarAsync(m.Carla, null, null, null, 50, default);
        Assert.Equal(new[] { "Ana López", "Beto Ruiz" }, r.Select(x => x.Nombre).ToArray()); // los dos comparten grupo… pero Carla no está
        Assert.All(r, x => Assert.False(x.EsAmigo));
        var r2 = await m.Social.BuscarAsync(m.Beto, null, null, null, 50, default);
        Assert.True(r2.Single(x => x.Nombre == "Ana López").EsAmigo); Assert.False(r2.Single(x => x.Nombre == "Carlita").EsAmigo);
        Assert.Equal("Ana López", r2[0].Nombre);
    }

    [Fact]
    public async Task Anadir_amigo_exige_poder_tratar_con_la_persona_y_es_idempotente()
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Social.AnadirAmigoAsync(m.Beto, m.Dani, default)); // no buscable y sin relación
        await Assert.ThrowsAsync<NegocioException>(() => m.Social.AnadirAmigoAsync(m.Beto, m.Beto, default));
        await m.Social.AnadirAmigoAsync(m.Beto, m.Ana, default); await m.Social.AnadirAmigoAsync(m.Beto, m.Ana, default);
        Assert.Single(await m.Grupos.ContactosAsync(m.Beto, default));
        await m.Social.AnadirAmigoAsync(m.Dani, m.Beto, default);                     // Dani sí puede añadir a un buscable
        await m.Social.AnadirAmigoAsync(m.Beto, m.Dani, default);                     // y ahora Beto puede tratar con Dani: le añadió
    }

    [Fact]
    public async Task Whatsapp_solo_se_da_si_la_persona_lo_comparte_y_se_puede_tratar()
    {
        var m = await Crear();
        Assert.Equal("600123123", await m.Social.WhatsappAsync(m.Beto, m.Ana, default));
        Assert.Null(await m.Social.WhatsappAsync(m.Ana, m.Beto, default));          // Beto no tiene teléfono
        await m.Perfil.EstablecerAsync(m.Ana, new("telefono_visible", false), default);
        Assert.Null(await m.Social.WhatsappAsync(m.Beto, m.Ana, default));
        await m.Perfil.EstablecerAsync(m.Ana, new("telefono_visible", true), default);
        await m.Perfil.EstablecerAsync(m.Ana, new("buscable", false), default);     // sin relación y no buscable: nada
        Assert.Null(await m.Social.WhatsappAsync(m.Beto, m.Ana, default));
        Assert.Null(await m.Social.WhatsappAsync(m.Beto, Guid.NewGuid(), default));
    }

    // ───────── Mensajes ─────────
    [Fact]
    public async Task Mensajes_conversaciones_y_marcar_como_leidos()
    {
        var m = await Crear();
        await m.Social.EnviarAsync(m.Beto, m.Ana, "  Hola  ", default);
        await m.Social.EnviarAsync(m.Beto, m.Ana, "¿Jugamos?", default);
        await m.Social.EnviarAsync(m.Ana, m.Beto, "Claro", default);
        await m.Social.EnviarAsync(m.Carla, m.Ana, "Buenas", default);
        var hilo = await m.Social.MensajesAsync(m.Ana, m.Beto, default);
        Assert.Equal(new[] { "Hola", "¿Jugamos?", "Claro" }, hilo.Select(x => x.Texto).ToArray());
        Assert.Equal(new[] { false, false, true }, hilo.Select(x => x.Mio).ToArray());
        Assert.Empty(await m.Social.MensajesAsync(m.Dani, m.Beto, default));          // los ajenos no ven nada
        var conv = await m.Social.ConversacionesAsync(m.Ana, default);
        Assert.Equal(2, conv.Count);
        var cb = conv.Single(c => c.ConId == m.Beto);
        Assert.Equal(("Beto Ruiz", "Claro", 2), (cb.Nombre, cb.Ultimo, cb.SinLeer));
        Assert.Equal(1, conv.Single(c => c.ConId == m.Carla).SinLeer);
        await m.Social.MarcarLeidosAsync(m.Ana, m.Beto, default);
        Assert.Equal(0, (await m.Social.ConversacionesAsync(m.Ana, default)).Single(c => c.ConId == m.Beto).SinLeer);
        Assert.Equal(1, (await m.Social.ConversacionesAsync(m.Ana, default)).Single(c => c.ConId == m.Carla).SinLeer);
        Assert.Equal(1, (await m.Social.ConversacionesAsync(m.Beto, default)).Single().SinLeer); // solo cuenta lo que me escriben: el «Claro» de Ana
    }

    [Fact]
    public async Task Enviar_valida_el_texto_y_exige_poder_tratar_con_el_destinatario()
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Social.EnviarAsync(m.Beto, m.Ana, "   ", default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Social.EnviarAsync(m.Beto, m.Ana, new string('x', 1001), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Social.EnviarAsync(m.Beto, m.Dani, "hola", default));   // no buscable
        await Assert.ThrowsAsync<NegocioException>(() => m.Social.EnviarAsync(m.Beto, m.Beto, "hola", default));
        await m.Social.EnviarAsync(m.Dani, m.Beto, "hola", default);                                              // Dani escribe a un buscable
        // Escribir no crea amistad: como en el SQL original, Beto aún no puede contestar a alguien no buscable que no es su amigo.
        await Assert.ThrowsAsync<NegocioException>(() => m.Social.EnviarAsync(m.Beto, m.Dani, "¿qué tal?", default));
        await m.Social.AnadirAmigoAsync(m.Dani, m.Beto, default);
        await m.Social.EnviarAsync(m.Beto, m.Dani, "¿qué tal?", default);                                         // ahora Dani le tiene de amigo: ya hay relación
    }

    // ───────── Ajustes del perfil ─────────
    [Fact]
    public async Task Ajustes_se_leen_se_guardan_limpios_y_validan_el_telefono()
    {
        var m = await Crear();
        var a = await m.Perfil.AjustesAsync(m.Beto, default);
        Assert.Equal(("beto@x.es", "Beto", "Ruiz", "Leganés", "Madrid", "", true, false), (a.Email, a.Nombre, a.Apellidos, a.Localidad, a.Provincia, a.Telefono, a.Buscable, a.RankingGlobal));
        Assert.True(a.Notificaciones);
        await m.Perfil.GuardarDatosAsync(m.Beto, new("  Humberto ", " ", " Getafe ", "Madrid", " 611222333 "), default);
        a = await m.Perfil.AjustesAsync(m.Beto, default);
        Assert.Equal(("Humberto", "", "Getafe", "611222333"), (a.Nombre, a.Apellidos, a.Localidad, a.Telefono));
        await Assert.ThrowsAsync<NegocioException>(() => m.Perfil.GuardarDatosAsync(m.Beto, new("B", null, null, null, "123"), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Perfil.GuardarDatosAsync(m.Beto, new("B", new string('a', 81), null, null, null), default));
        await m.Perfil.GuardarDatosAsync(m.Beto, new("Beto", null, null, null, "  "), default);
        Assert.Equal("", (await m.Perfil.AjustesAsync(m.Beto, default)).Telefono);
    }

    [Fact]
    public async Task Cada_preferencia_cambia_su_interruptor_y_una_desconocida_se_rechaza()
    {
        var m = await Crear();
        foreach (var p in new[] { "ranking_global", "ranking_provincia", "ranking_localidad", "telefono_visible" }) await m.Perfil.EstablecerAsync(m.Beto, new(p, true), default);
        foreach (var p in new[] { "notificaciones", "buscable" }) await m.Perfil.EstablecerAsync(m.Beto, new(p, false), default);
        var a = await m.Perfil.AjustesAsync(m.Beto, default);
        Assert.Equal(new[] { true, true, true, true, false, false }, new[] { a.RankingGlobal, a.RankingProvincia, a.RankingLocalidad, a.TelefonoVisible, a.Notificaciones, a.Buscable });
        await Assert.ThrowsAsync<NegocioException>(() => m.Perfil.EstablecerAsync(m.Beto, new("admin", true), default));
        Assert.Empty(await m.Social.BuscarAsync(m.Ana, "Beto", null, null, 50, default)); // ya no es buscable
    }
}
