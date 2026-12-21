using System.Text.Json;
using Xunit;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Amistosos;
using IberiaTechnology.LigariaFriends.Services.Application.Grupos;
using IberiaTechnology.LigariaFriends.Services.Application.Ligas;
using IberiaTechnology.LigariaFriends.Services.Application.Ranking;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Tests;

public class Fase4Tests
{
    private sealed class Reloj(DateTimeOffset t) : TimeProvider { public DateTimeOffset Ahora = t; public override DateTimeOffset GetUtcNow() => Ahora; }
    private sealed class Ctx(DbContextOptions<LigariaFriendsDbContext> o) : LigariaFriendsDbContext(o);

    private sealed class Mundo
    {
        public Ctx Db = null!; public Reloj Reloj = null!;
        public AmistososService Am = null!; public ConfirmacionesService Conf = null!; public MarcadorService Marc = null!; public RankingService Rank = null!;
        public LigasService Ligas = null!; public GruposService Grupos = null!;
        public Guid Admin, A, B, C, Ajeno; public Guid Grupo;
    }

    private static Guid Usr(Ctx db, string n, string? apodo = null, string? prov = null, string? loc = null, bool rg = false, bool rp = false, bool rl = false)
    { var u = new Usuario { Id = Guid.NewGuid(), Email = n + "@x.es", Nombre = n, Apodo = apodo, Provincia = prov, Localidad = loc, RankingGlobal = rg, RankingProvincia = rp, RankingLocalidad = rl }; db.Usuarios.Add(u); return u.Id; }

    private sealed class Sin : IInvitacionGrupoNotifier { public Task EnviarAsync(string d, string g, string i, string e, CancellationToken ct) => Task.CompletedTask; }

    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new Ctx(o), Reloj = new Reloj(new DateTimeOffset(2026, 6, 1, 12, 0, 0, TimeSpan.Zero)) };
        m.Admin = Usr(m.Db, "Admin", prov: "Madrid", loc: "Getafe", rg: true, rp: true, rl: true);
        m.A = Usr(m.Db, "Ana", prov: "Madrid", loc: "Getafe", rg: true, rp: true, rl: true);
        m.B = Usr(m.Db, "Beto", apodo: "Betito", prov: "madrid ", loc: "Getafe", rg: true, rp: true);
        m.C = Usr(m.Db, "Carla", prov: "Valencia", rg: true);
        m.Ajeno = Usr(m.Db, "Ajeno");
        var g = new Grupo { Id = Guid.NewGuid(), Nombre = "G", CodigoInvitacion = "ABCDEF0123", CreadoPor = m.Admin };
        m.Grupo = g.Id; m.Db.Grupos.Add(g);
        m.Db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = m.Admin, Rol = RolGrupo.Admin });
        foreach (var u in new[] { m.A, m.B, m.C }) m.Db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = u, Rol = RolGrupo.Miembro });
        await m.Db.SaveChangesAsync();
        m.Am = new AmistososService(m.Db, m.Reloj); m.Conf = new ConfirmacionesService(m.Db, m.Reloj); m.Marc = new MarcadorService(m.Db, m.Reloj);
        m.Rank = new RankingService(m.Db, m.Reloj); m.Ligas = new LigasService(m.Db, m.Reloj); m.Grupos = new GruposService(m.Db, new Sin(), m.Reloj);
        return m;
    }

    private static SetRequest S(int l, int v) => new(l, v, null, null);
    private static RegistrarResultadoRequest Gana2a0 = new([S(6, 1), S(6, 2)]);
    private static RegistrarResultadoRequest Pierde0a2 = new([S(1, 6), S(2, 6)]);

    private static Task<Guid> Individual(Mundo m, Guid quien, Guid l, Guid v, Guid? grupo = null, int sets = 2) =>
        m.Am.CrearAsync(quien, new(grupo, "PADEL", [l], [v], sets, null, null), default);

    // ───────── Amistosos ─────────
    [Fact]
    public async Task Crear_un_amistoso_de_grupo_valida_pertenencia_lados_y_formato_y_lo_ven_los_miembros_con_los_nombres()
    {
        var m = await Crear();
        var id = await m.Am.CrearAsync(m.A, new(m.Grupo, "TENIS", [m.A], [m.B], 3, null, "  Pista 1 "), default);
        var a = Assert.Single(await m.Am.ListarAsync(m.C, m.Grupo, default));
        Assert.Equal((id, "TENIS", "Ana", "Betito", "PROPUESTO", 3, "Pista 1", m.A), (a.Id, a.Deporte, a.LocalNombre, a.VisitanteNombre, a.Estado, a.SetsParaGanar, a.Lugar, a.CreadoPor));
        Assert.Empty(await m.Am.ListarAsync(m.A, null, default));                                        // es de grupo, no «sin grupo»
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.ListarAsync(m.Ajeno, m.Grupo, default));  // no es del grupo
        Task Crea(CrearAmistosoRequest r) => m.Am.CrearAsync(m.A, r, default);
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new(m.Grupo, "PADEL", [m.A], [m.A], 2, null, null)));                 // mismo jugador en los dos lados
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new(m.Grupo, "PADEL", [m.A, m.B], [m.C], 2, null, null)));            // lados desiguales
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new(m.Grupo, "PADEL", [m.A, m.A], [m.B, m.C], 2, null, null)));       // repetido
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new(m.Grupo, "PADEL", [m.A], [m.B], 4, null, null)));                 // sets
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new(m.Grupo, "FUTBOL", [m.A], [m.B], 2, null, null)));                // deporte
        await Assert.ThrowsAsync<NegocioException>(() => Crea(new(m.Grupo, "PADEL", [m.A], [m.Ajeno], 2, null, null)));             // ajeno al grupo y no es amigo
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.CrearAsync(m.Ajeno, new(m.Grupo, "PADEL", [m.A], [m.B], 2, null, null), default)); // no pertenece
        var dobles = await m.Am.CrearAsync(m.A, new(m.Grupo, "PADEL", [m.A, m.Admin], [m.B, m.C], 2, DateTimeOffset.UtcNow.AddDays(1), null), default);
        Assert.Equal(("Admin / Ana", "Betito / Carla", "PROGRAMADO"), ((await m.Am.ListarAsync(m.A, m.Grupo, default)).Single(x => x.Id == dobles) is var d ? (d.LocalNombre, d.VisitanteNombre, d.Estado) : default));
    }

    [Fact]
    public async Task Un_amistoso_sin_grupo_solo_con_amigos_y_lo_ven_el_creador_y_los_jugadores()
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => Individual(m, m.Ajeno, m.Ajeno, m.A));                 // A no es amigo ni comparte grupo con Ajeno
        await m.Db.Contactos.AddAsync(new Contacto { UsuarioId = m.Ajeno, ContactoId = m.A }); await m.Db.SaveChangesAsync();
        var id = await Individual(m, m.Ajeno, m.Ajeno, m.A);
        Assert.Equal(id, Assert.Single(await m.Am.ListarAsync(m.Ajeno, null, default)).Id);                     // creador
        Assert.Equal(id, Assert.Single(await m.Am.ListarAsync(m.A, null, default)).Id);                         // jugador
        Assert.Empty(await m.Am.ListarAsync(m.C, null, default));                                               // otro: no lo ve
    }

    [Fact]
    public async Task Registrar_resultado_de_un_amistoso_valida_permisos_y_sets_y_lo_confirma_quien_lo_registra()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.RegistrarResultadoAsync(m.C, id, Gana2a0, default));      // miembro ajeno al partido
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.RegistrarResultadoAsync(m.A, id, new([S(6, 1)]), default)); // faltan sets
        Assert.Equal("LOCAL", await m.Am.RegistrarResultadoAsync(m.A, id, Gana2a0, default));
        var a = Assert.Single(await m.Am.ListarAsync(m.C, m.Grupo, default));
        Assert.Equal(("JUGADO", "LOCAL", "6-1 6-2"), (a.Estado, a.Ganador, a.Resultado));
        var c = Assert.Single(await m.Conf.DelGrupoAsync(m.B, m.Grupo, default));
        Assert.Equal((2, 1, true, false, false), (c.Total, c.Confirmados, c.YoJuego, c.YoConfirmado, c.Confirmado));      // Ana ya confirmó; Beto no
        await m.Am.RegistrarResultadoAsync(m.Admin, id, Pierde0a2, default);                                             // el admin del grupo puede corregirlo (no juega)
        c = Assert.Single(await m.Conf.DelGrupoAsync(m.B, m.Grupo, default));
        Assert.Equal((0, "VISITANTE"), (c.Confirmados, (await m.Am.ListarAsync(m.C, m.Grupo, default)).Single().Ganador == "VISITANTE" ? "VISITANTE" : "?"));
    }

    // ───────── Confirmación ─────────
    [Fact]
    public async Task El_resultado_queda_confirmado_cuando_confirman_todos_o_pasan_24_horas()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await Assert.ThrowsAsync<NegocioException>(() => m.Conf.ConfirmarAsync(m.B, id, null, default));            // sin resultado aún
        await m.Am.RegistrarResultadoAsync(m.A, id, Gana2a0, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Conf.ConfirmarAsync(m.C, id, null, default));            // no juega
        await Assert.ThrowsAsync<NegocioException>(() => m.Conf.ConfirmarAsync(m.B, null, null, default));          // falta el partido
        var antes = (await m.Conf.DelGrupoAsync(m.B, m.Grupo, default)).Single();
        Assert.False(antes.Confirmado); Assert.Equal(m.Reloj.Ahora.AddHours(24), antes.ConfirmaHasta);
        await m.Conf.ConfirmarAsync(m.B, id, null, default); await m.Conf.ConfirmarAsync(m.B, id, null, default); // idempotente
        var tras = (await m.Conf.DelGrupoAsync(m.B, m.Grupo, default)).Single();
        Assert.Equal((2, true, true), (tras.Confirmados, tras.YoConfirmado, tras.Confirmado));
        // Otro partido: nadie del rival confirma, pero pasan 24 h.
        var id2 = await Individual(m, m.A, m.A, m.C, m.Grupo);
        await m.Am.RegistrarResultadoAsync(m.A, id2, Gana2a0, default);
        Assert.False((await m.Conf.DelGrupoAsync(m.A, m.Grupo, default)).Single(x => x.RefId == id2).Confirmado);
        m.Reloj.Ahora = m.Reloj.Ahora.AddHours(24);
        Assert.True((await m.Conf.DelGrupoAsync(m.A, m.Grupo, default)).Single(x => x.RefId == id2).Confirmado);
    }

    [Fact]
    public async Task Un_partido_de_liga_tambien_se_confirma_y_su_registro_confirma_a_quien_lo_registra()
    {
        var m = await Crear();
        var liga = await m.Ligas.CrearAsync(m.Admin, m.Grupo, new("Liga", "PADEL", "INDIVIDUAL", 2), default);
        foreach (var (u, n) in new[] { (m.A, "Ana"), (m.B, "Beto") }) await m.Ligas.AgregarParticipanteAsync(m.Admin, liga, new(n, [u]), default);
        await m.Ligas.GenerarCalendarioAsync(m.Admin, liga, default);
        var p = (await m.Ligas.PartidosAsync(m.A, liga, default)).Single();
        await m.Ligas.RegistrarResultadoAsync(m.A, p.Id, Gana2a0, default);
        var c = Assert.Single(await m.Conf.DelGrupoAsync(m.B, m.Grupo, default));
        Assert.Equal((p.Id, 2, 1, true, false), (c.RefId, c.Total, c.Confirmados, c.YoJuego, c.YoConfirmado));
        await m.Conf.ConfirmarAsync(m.B, null, p.Id, default);
        Assert.True((await m.Conf.DelGrupoAsync(m.A, m.Grupo, default)).Single().Confirmado);
        await m.Ligas.RegistrarResultadoAsync(m.Admin, p.Id, Pierde0a2, default);                // el admin lo corrige: se anulan las confirmaciones
        c = Assert.Single(await m.Conf.DelGrupoAsync(m.A, m.Grupo, default));
        Assert.Equal((0, false), (c.Confirmados, c.Confirmado));
    }

    // ───────── Borrado autorizado ─────────
    [Fact]
    public async Task Un_partido_con_resultado_se_borra_cuando_lo_autorizan_todos_sus_jugadores()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await m.Am.RegistrarResultadoAsync(m.A, id, Gana2a0, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.EliminarAsync(m.A, id, default));                       // con resultado no se borra a mano
        await Assert.ThrowsAsync<NegocioException>(() => m.Conf.AutorizarBorradoAsync(m.C, id, null, default));        // no es jugador
        Assert.False(await m.Conf.AutorizarBorradoAsync(m.A, id, null, default));
        var c = Assert.Single(await m.Conf.DelGrupoAsync(m.B, m.Grupo, default));
        Assert.Equal((1, false), (c.BorradoAutorizado, c.YoAutoriceBorrado));                                           // Beto ve 1 autorización, no la suya
        Assert.Equal(0, Assert.Single(await m.Conf.DelGrupoAsync(m.C, m.Grupo, default)).BorradoAutorizado);            // un no jugador no ve el recuento
        await m.Conf.RetirarAutorizacionAsync(m.A, id, null, default);
        Assert.Equal(0, (await m.Conf.DelGrupoAsync(m.B, m.Grupo, default)).Single().BorradoAutorizado);
        await m.Conf.AutorizarBorradoAsync(m.A, id, null, default);
        Assert.True(await m.Conf.AutorizarBorradoAsync(m.B, id, null, default));                                        // el último lo borra
        Assert.Empty(await m.Am.ListarAsync(m.A, m.Grupo, default));
        Assert.Empty(await m.Db.Confirmaciones.ToListAsync()); Assert.Empty(await m.Db.BorradoAutorizaciones.ToListAsync()); Assert.Empty(await m.Db.AmistososJugadores.ToListAsync());
    }

    [Fact]
    public async Task Cambiar_el_resultado_anula_las_autorizaciones_de_borrado()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await m.Am.RegistrarResultadoAsync(m.A, id, Gana2a0, default);
        await m.Conf.AutorizarBorradoAsync(m.A, id, null, default);
        await m.Am.RegistrarResultadoAsync(m.A, id, Pierde0a2, default);
        Assert.Empty(await m.Db.BorradoAutorizaciones.ToListAsync());
    }

    [Fact]
    public async Task Un_amistoso_sin_resultado_lo_borra_su_creador_o_el_admin_y_nadie_mas()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.EliminarAsync(m.B, id, default));
        await m.Am.EliminarAsync(m.Admin, id, default);
        Assert.Empty(await m.Db.Amistosos.ToListAsync());
        var id2 = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await m.Am.EliminarAsync(m.A, id2, default);
        Assert.Empty(await m.Db.AmistososJugadores.ToListAsync());
    }

    [Fact]
    public async Task Eliminar_el_grupo_borra_sus_amistosos_partidos_confirmaciones_y_marcadores()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await m.Am.RegistrarResultadoAsync(m.A, id, Gana2a0, default);
        await m.Marc.PublicarAsync(m.A, id, null, JsonDocument.Parse("{\"x\":1}").RootElement, default);
        var liga = await m.Ligas.CrearAsync(m.Admin, m.Grupo, new("Liga", "PADEL", "INDIVIDUAL", 2), default);
        foreach (var (u, n) in new[] { (m.A, "Ana"), (m.B, "Beto") }) await m.Ligas.AgregarParticipanteAsync(m.Admin, liga, new(n, [u]), default);
        await m.Ligas.GenerarCalendarioAsync(m.Admin, liga, default);
        var p = (await m.Ligas.PartidosAsync(m.A, liga, default)).Single();
        await m.Ligas.RegistrarResultadoAsync(m.A, p.Id, Gana2a0, default);
        await m.Marc.PublicarAsync(m.A, null, p.Id, JsonDocument.Parse("{\"x\":2}").RootElement, default);
        await m.Grupos.EliminarAsync(m.Admin, m.Grupo, default);
        Assert.Empty(await m.Db.Amistosos.ToListAsync()); Assert.Empty(await m.Db.Partidos.ToListAsync());
        Assert.Empty(await m.Db.Confirmaciones.ToListAsync()); Assert.Empty(await m.Db.Marcadores.ToListAsync());
    }

    // ───────── Marcador en directo ─────────
    [Fact]
    public async Task El_marcador_lo_publica_quien_puede_puntuar_y_lo_ven_los_del_grupo_o_los_jugadores()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        var estado = JsonDocument.Parse("{\"sets\":[[6,4]],\"juegosL\":2}").RootElement;
        await Assert.ThrowsAsync<NegocioException>(() => m.Marc.PublicarAsync(m.C, id, null, estado, default));            // miembro ajeno al partido
        await Assert.ThrowsAsync<NegocioException>(() => m.Marc.PublicarAsync(m.A, id, id, estado, default));              // dos ids
        await Assert.ThrowsAsync<NegocioException>(() => m.Marc.PublicarAsync(m.A, id, null, JsonDocument.Parse("[1]").RootElement, default));
        Assert.Null(await m.Marc.VerAsync(m.C, id, null, default));
        await m.Marc.PublicarAsync(m.A, id, null, estado, default);
        Assert.Equal("{\"sets\":[[6,4]],\"juegosL\":2}", await m.Marc.VerAsync(m.C, id, null, default));                  // otro miembro del grupo
        Assert.Null(await m.Marc.VerAsync(m.Ajeno, id, null, default));                                                    // ajeno al grupo
        Assert.Equal(new[] { id }, await m.Marc.EnDirectoAsync(m.C, m.Grupo, default));
        await m.Marc.PublicarAsync(m.B, id, null, JsonDocument.Parse("{\"juegosL\":3}").RootElement, default);              // el rival lo actualiza
        Assert.Contains("3", (await m.Marc.VerAsync(m.A, id, null, default))!);
        Assert.Single(await m.Db.Marcadores.ToListAsync());                                                                 // se actualiza, no se duplica
        await m.Marc.PublicarAsync(m.A, id, null, null, default);                                                           // se retira
        Assert.Null(await m.Marc.VerAsync(m.A, id, null, default)); Assert.Empty(await m.Marc.EnDirectoAsync(m.C, m.Grupo, default));
    }

    [Fact]
    public async Task Un_marcador_abandonado_deja_de_estar_en_directo_pasadas_tres_horas_y_los_amistosos_sin_grupo_son_privados()
    {
        var m = await Crear();
        await m.Db.Contactos.AddAsync(new Contacto { UsuarioId = m.A, ContactoId = m.C }); await m.Db.SaveChangesAsync();
        var id = await Individual(m, m.A, m.A, m.C);                                                                       // sin grupo
        await m.Marc.PublicarAsync(m.A, id, null, JsonDocument.Parse("{}").RootElement, default);
        Assert.Equal(new[] { id }, await m.Marc.EnDirectoAsync(m.C, null, default));                                       // el rival lo sigue
        Assert.Empty(await m.Marc.EnDirectoAsync(m.B, null, default));                                                     // B no tiene relación
        m.Reloj.Ahora = m.Reloj.Ahora.AddHours(3).AddMinutes(1);
        Assert.Empty(await m.Marc.EnDirectoAsync(m.C, null, default));
    }

    [Fact]
    public async Task Puntos_del_amistoso_se_guardan_solo_con_resultado_y_un_resultado_nuevo_los_borra()
    {
        var m = await Crear();
        var id = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.GuardarPuntosAsync(m.A, id, "LLVV", default));              // sin resultado
        await m.Am.RegistrarResultadoAsync(m.A, id, Gana2a0, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.GuardarPuntosAsync(m.A, id, "LLX", default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Am.GuardarPuntosAsync(m.C, id, "LLVV", default));              // no puede
        await m.Am.GuardarPuntosAsync(m.B, id, "LLLVVL", default);
        Assert.Equal((4, 2), ((await m.Db.ResultadosPuntosAmistoso.SingleAsync()).PuntosLocal, (await m.Db.ResultadosPuntosAmistoso.SingleAsync()).PuntosVisitante));
        await m.Am.RegistrarResultadoAsync(m.A, id, Gana2a0, default);
        Assert.Empty(await m.Db.ResultadosPuntosAmistoso.ToListAsync());
    }

    // ───────── Rankings y estadísticas ─────────
    private static async Task Jugar(Mundo m, Guid l, Guid v, bool gana, Guid? grupo, bool confirmar = true)
    {
        var id = await Individual(m, l, l, v, grupo);
        await m.Am.RegistrarResultadoAsync(l, id, gana ? Gana2a0 : Pierde0a2, default);
        if (confirmar) await m.Conf.ConfirmarAsync(v, id, null, default);
    }

    [Fact]
    public async Task El_ranking_de_grupo_cuenta_solo_resultados_confirmados_a_10_puntos_por_victoria()
    {
        var m = await Crear();
        await Jugar(m, m.A, m.B, true, m.Grupo);                    // gana Ana (confirmado)
        await Jugar(m, m.A, m.C, true, m.Grupo);                    // gana Ana (confirmado)
        await Jugar(m, m.B, m.C, true, m.Grupo, confirmar: false);  // sin confirmar: no cuenta aún
        var r = await m.Rank.GrupoAsync(m.C, m.Grupo, default);
        Assert.Equal(new[] { "Ana", "Betito", "Carla", "Admin" }.Order().ToArray(), r.Select(x => x.Nombre).Order().ToArray());   // todos los miembros
        var ana = r.Single(x => x.Nombre == "Ana"); var beto = r.Single(x => x.Nombre == "Betito"); var admin = r.Single(x => x.Nombre == "Admin");
        Assert.Equal((2, 2, 20, 1.0m), (ana.Jugados, ana.Ganados, ana.Puntos, ana.Puntaje));
        Assert.Equal((1, 0, 0), (beto.Jugados, beto.Ganados, beto.Puntos));
        Assert.Equal((0, 0, 0m), (admin.Jugados, admin.Ganados, admin.Puntaje));
        Assert.Equal("Ana", r[0].Nombre);
        m.Reloj.Ahora = m.Reloj.Ahora.AddHours(25);                 // pasa el plazo: el tercero ya cuenta
        var r2 = await m.Rank.GrupoAsync(m.C, m.Grupo, default);
        Assert.Equal((1, 10), (r2.Single(x => x.Nombre == "Betito").Ganados, r2.Single(x => x.Nombre == "Betito").Puntos));
        await Assert.ThrowsAsync<NegocioException>(() => m.Rank.GrupoAsync(m.Ajeno, m.Grupo, default));
    }

    [Fact]
    public async Task Rankings_global_provincia_y_localidad_solo_incluyen_a_quien_se_unio_y_comparte_zona()
    {
        var m = await Crear();
        await Jugar(m, m.A, m.B, true, m.Grupo);
        Assert.Equal(new[] { "Ana", "Admin", "Betito", "Carla" }.Order().ToArray(), (await m.Rank.GlobalAsync(m.A, 100, default)).Select(x => x.Nombre).Order().ToArray());
        Assert.Equal("Ana", (await m.Rank.GlobalAsync(m.A, 100, default))[0].Nombre);
        Assert.Single(await m.Rank.GlobalAsync(m.A, 1, default));
        // Provincia de Ana: Madrid (Beto la tiene con mayúsculas/espacios distintos); Carla es de Valencia.
        Assert.Equal(new[] { "Admin", "Ana", "Betito" }, (await m.Rank.ProvinciaAsync(m.A, 100, default)).Select(x => x.Nombre).Order().ToArray());
        // Localidad: Getafe (Madrid) con la opción activada: Beto no la activó.
        Assert.Equal(new[] { "Admin", "Ana" }, (await m.Rank.LocalidadAsync(m.A, 100, default)).Select(x => x.Nombre).Order().ToArray());
        Assert.Empty(await m.Rank.ProvinciaAsync(m.Ajeno, 100, default));                          // sin provincia: sin ranking
        Assert.Empty(await m.Rank.LocalidadAsync(m.Ajeno, 100, default));
    }

    [Fact]
    public async Task Estadisticas_suman_sets_juegos_y_puntos_solo_de_partidos_confirmados()
    {
        var m = await Crear();
        var id1 = await Individual(m, m.A, m.A, m.B, m.Grupo);
        await m.Am.RegistrarResultadoAsync(m.A, id1, new([S(6, 4), S(3, 6), S(7, 5)]), default);   // Ana gana 2-1, juegos 16-15
        await m.Am.GuardarPuntosAsync(m.A, id1, "LLLLVVLL", default);                               // 6 puntos L, 2 V
        await m.Conf.ConfirmarAsync(m.B, id1, null, default);
        await Jugar(m, m.B, m.A, true, m.Grupo, confirmar: false);                                  // sin confirmar: no cuenta
        var ana = await m.Rank.MiasAsync(m.A, default);
        Assert.Equal((1, 1, 2, 1, 16, 15), (ana.Partidos, ana.Ganados, ana.SetsGanados, ana.SetsPerdidos, ana.JuegosGanados, ana.JuegosPerdidos));
        Assert.Equal((1, 6, 2), (ana.PartidosConPuntos, ana.PuntosGanados, ana.PuntosPerdidos));
        var beto = (await m.Rank.GrupoEstadisticasAsync(m.A, m.Grupo, default)).Single(x => x.Nombre == "Betito");
        Assert.Equal((1, 0, 1, 2, 15, 16, 2, 6), (beto.Partidos, beto.Ganados, beto.SetsGanados, beto.SetsPerdidos, beto.JuegosGanados, beto.JuegosPerdidos, beto.PuntosGanados, beto.PuntosPerdidos));
        Assert.Equal(4, (await m.Rank.GrupoEstadisticasAsync(m.A, m.Grupo, default)).Count);
        await Assert.ThrowsAsync<NegocioException>(() => m.Rank.GrupoEstadisticasAsync(m.Ajeno, m.Grupo, default));
    }

    [Fact]
    public async Task Las_estadisticas_incluyen_los_partidos_de_liga_y_en_dobles_son_las_de_la_pareja()
    {
        var m = await Crear();
        var liga = await m.Ligas.CrearAsync(m.Admin, m.Grupo, new("Parejas", "PADEL", "PAREJAS", 2), default);
        await m.Ligas.AgregarParticipanteAsync(m.Admin, liga, new("A+B", [m.A, m.B]), default);
        await m.Ligas.AgregarParticipanteAsync(m.Admin, liga, new("C+Admin", [m.C, m.Admin]), default);
        await m.Ligas.GenerarCalendarioAsync(m.Admin, liga, default);
        var p = (await m.Ligas.PartidosAsync(m.A, liga, default)).Single();                       // con la misma hora de alta el orden de los participantes es arbitrario
        await m.Ligas.RegistrarResultadoAsync(m.Admin, p.Id, p.LocalNombre == "A+B" ? Gana2a0 : Pierde0a2, default);   // gana siempre A+B
        foreach (var u in new[] { m.A, m.B, m.C, m.Admin }) await m.Conf.ConfirmarAsync(u, null, p.Id, default);
        var a = await m.Rank.MiasAsync(m.A, default); var c = await m.Rank.MiasAsync(m.C, default);
        Assert.Equal((1, 1, 2, 0, 12, 3), (a.Partidos, a.Ganados, a.SetsGanados, a.SetsPerdidos, a.JuegosGanados, a.JuegosPerdidos));
        Assert.Equal((1, 0, 0, 2, 3, 12), (c.Partidos, c.Ganados, c.SetsGanados, c.SetsPerdidos, c.JuegosGanados, c.JuegosPerdidos));
        Assert.Equal(1, (await m.Rank.MiasAsync(m.B, default)).Ganados);                           // su pareja también
        Assert.Equal((1, 20), (((await m.Rank.GrupoAsync(m.A, m.Grupo, default)).Single(x => x.Nombre == "Ana") is var an ? an.Jugados : 0), (await m.Rank.GrupoAsync(m.A, m.Grupo, default)).Sum(x => x.Puntos)));
    }

    [Fact]
    public async Task El_ranking_y_las_estadisticas_se_pueden_pedir_por_deporte()
    {
        var m = await Crear();
        var liga = await m.Ligas.CrearAsync(m.Admin, m.Grupo, new("Parejas", "PADEL", "PAREJAS", 2), default);
        await m.Ligas.AgregarParticipanteAsync(m.Admin, liga, new("A+B", [m.A, m.B]), default);
        await m.Ligas.AgregarParticipanteAsync(m.Admin, liga, new("C+Admin", [m.C, m.Admin]), default);
        await m.Ligas.GenerarCalendarioAsync(m.Admin, liga, default);
        var p = (await m.Ligas.PartidosAsync(m.A, liga, default)).Single();
        await m.Ligas.RegistrarResultadoAsync(m.Admin, p.Id, Gana2a0, default);
        foreach (var u in new[] { m.A, m.B, m.C, m.Admin }) await m.Conf.ConfirmarAsync(u, null, p.Id, default);

        Assert.Equal(1, (await m.Rank.MiasAsync(m.A, default, "PADEL")).Partidos);
        Assert.Equal(0, (await m.Rank.MiasAsync(m.A, default, "TENIS")).Partidos);
        Assert.Equal(4, (await m.Rank.GrupoAsync(m.A, m.Grupo, default, "PADEL")).Sum(x => x.Jugados));
        Assert.Equal(0, (await m.Rank.GrupoAsync(m.A, m.Grupo, default, "PICKLEBALL")).Sum(x => x.Jugados));
        await Assert.ThrowsAsync<NegocioException>(() => m.Rank.MiasAsync(m.A, default, "GOLF"));
    }
}
