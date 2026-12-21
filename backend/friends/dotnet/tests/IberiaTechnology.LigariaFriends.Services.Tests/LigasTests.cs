using Xunit;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Ligas;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Tests;

public class LigasTests
{
    private sealed class Ctx(DbContextOptions<LigariaFriendsDbContext> o) : LigariaFriendsDbContext(o);

    private sealed class Mundo
    {
        public Ctx Db = null!; public LigasService S = null!;
        public Guid Admin, A, B, C, D, Fuera;      // Admin administra; A-D son miembros; Fuera no es del grupo
        public Guid Grupo;
    }

    private static Guid Usr(Ctx db, string n) { var u = new Usuario { Id = Guid.NewGuid(), Email = n + "@x.es", Nombre = n }; db.Usuarios.Add(u); return u.Id; }

    private static async Task<Mundo> Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new Ctx(o) };
        (m.Admin, m.A, m.B, m.C, m.D, m.Fuera) = (Usr(m.Db, "Admin"), Usr(m.Db, "A"), Usr(m.Db, "B"), Usr(m.Db, "C"), Usr(m.Db, "D"), Usr(m.Db, "Fuera"));
        var g = new Grupo { Id = Guid.NewGuid(), Nombre = "Grupo", CodigoInvitacion = "ABCDEF0123", CreadoPor = m.Admin };
        m.Grupo = g.Id; m.Db.Grupos.Add(g);
        m.Db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = m.Admin, Rol = RolGrupo.Admin });
        foreach (var u in new[] { m.A, m.B, m.C, m.D }) m.Db.GruposMiembros.Add(new GrupoMiembro { GrupoId = g.Id, UsuarioId = u, Rol = RolGrupo.Miembro });
        await m.Db.SaveChangesAsync();
        m.S = new LigasService(m.Db, TimeProvider.System);
        return m;
    }

    private static Task<Guid> Liga(Mundo m, string modalidad = "INDIVIDUAL", int sets = 2) =>
        m.S.CrearAsync(m.Admin, m.Grupo, new("Liga de otoño", "PADEL", modalidad, sets), default);

    private static async Task<List<Guid>> Inscribir(Mundo m, Guid liga, params Guid[] usuarios)
    {
        var l = new List<Guid>();
        foreach (var u in usuarios) l.Add(await m.S.AgregarParticipanteAsync(m.Admin, liga, new("J" + l.Count, [u]), default));
        return l;
    }

    // ───────── Ligas y permisos ─────────
    [Fact]
    public async Task Solo_el_administrador_crea_ligas_y_cualquier_miembro_las_ve_con_sus_contadores()
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.S.CrearAsync(m.A, m.Grupo, new("Mi liga", "TENIS", "INDIVIDUAL", 2), default));
        var id = await Liga(m);
        var l = Assert.Single(await m.S.LigasAsync(m.A, m.Grupo, default));
        Assert.Equal((id, "Liga de otoño", "PADEL", "INDIVIDUAL", "BORRADOR", 2, 0, 0, 0), (l.Id, l.Nombre, l.Deporte, l.Modalidad, l.Estado, l.SetsParaGanar, l.Participantes, l.Partidos, l.PartidosJugados));
        await Assert.ThrowsAsync<NegocioException>(() => m.S.LigasAsync(m.Fuera, m.Grupo, default));           // no es del grupo
        await Assert.ThrowsAsync<NegocioException>(() => m.S.ParticipantesAsync(m.Fuera, id, default));
    }

    [Theory]
    [InlineData("x", "PADEL", "INDIVIDUAL", 2)]
    [InlineData("Liga", "FUTBOL", "INDIVIDUAL", 2)]
    [InlineData("Liga", "PADEL", "TRIOS", 2)]
    [InlineData("Liga", "PADEL", "INDIVIDUAL", 4)]
    [InlineData("Liga", "PADEL", "INDIVIDUAL", 0)]
    public async Task Crear_valida_nombre_deporte_modalidad_y_sets(string nombre, string deporte, string modalidad, int sets)
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.S.CrearAsync(m.Admin, m.Grupo, new(nombre, deporte, modalidad, sets), default));
    }

    // ───────── Participantes ─────────
    [Fact]
    public async Task Inscribir_valida_modalidad_pertenencia_duplicados_y_estado()
    {
        var m = await Crear();
        var liga = await Liga(m);
        await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.A, liga, new("X", [m.A]), default));                  // no es admin
        await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.Admin, liga, new(" ", [m.A]), default));              // nombre vacío
        await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.Admin, liga, new("Pareja", [m.A, m.B]), default));    // individual: 1 jugador
        await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.Admin, liga, new("Fuera", [m.Fuera]), default));      // no es del grupo
        await m.S.AgregarParticipanteAsync(m.Admin, liga, new("Ana", [m.A]), default);
        Assert.Equal("PARTICIPANTE_DUPLICADO", (await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.Admin, liga, new("ANA", [m.B]), default))).Codigo);
        Assert.Equal("JUGADOR_YA_INSCRITO", (await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.Admin, liga, new("Otro", [m.A]), default))).Codigo);
        Assert.Equal(new[] { m.A }, await m.S.JugadoresInscritosAsync(m.B, liga, default));
        Assert.Equal("Ana", Assert.Single(await m.S.ParticipantesAsync(m.B, liga, default)).Nombre);
    }

    [Fact]
    public async Task Las_parejas_llevan_dos_jugadores()
    {
        var m = await Crear();
        var liga = await Liga(m, "PAREJAS");
        await m.S.AgregarParticipanteAsync(m.Admin, liga, new("A+B", [m.A, m.B]), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.Admin, liga, new("Tres", [m.C, m.D, m.Admin]), default));
        var id = await m.S.AgregarParticipanteAsync(m.Admin, liga, new("C", [m.C]), default);    // incompleto: se permite añadirlo, pero bloquea el calendario
        await m.S.AgregarParticipanteAsync(m.Admin, liga, new("D+Admin", [m.D, m.Admin]), default);
        Assert.Equal("PARTICIPANTES_INCOMPLETOS", (await Assert.ThrowsAsync<NegocioException>(() => m.S.GenerarCalendarioAsync(m.Admin, liga, default))).Codigo);
        await m.S.QuitarParticipanteAsync(m.Admin, id, default);
        Assert.Equal(1, await m.S.GenerarCalendarioAsync(m.Admin, liga, default));
    }

    [Fact]
    public async Task Quitar_participantes_solo_el_admin_y_nunca_con_partidos()
    {
        var m = await Crear();
        var liga = await Liga(m);
        var ps = await Inscribir(m, liga, m.A, m.B);
        await Assert.ThrowsAsync<NegocioException>(() => m.S.QuitarParticipanteAsync(m.A, ps[0], default));
        await m.S.GenerarCalendarioAsync(m.Admin, liga, default);
        Assert.Equal("PARTICIPANTE_CON_PARTIDOS", (await Assert.ThrowsAsync<NegocioException>(() => m.S.QuitarParticipanteAsync(m.Admin, ps[0], default))).Codigo);
        // la liga ya empezó: no se admiten más participantes
        Assert.Equal("LIGA_EMPEZADA", (await Assert.ThrowsAsync<NegocioException>(() => m.S.AgregarParticipanteAsync(m.Admin, liga, new("Tarde", [m.C]), default))).Codigo);
    }

    // ───────── Calendario ─────────
    [Fact]
    public async Task Con_cuatro_participantes_hay_seis_partidos_en_tres_rondas_y_todos_se_enfrentan_una_vez()
    {
        var m = await Crear();
        var liga = await Liga(m);
        var ps = await Inscribir(m, liga, m.A, m.B, m.C, m.D);
        Assert.Equal(6, await m.S.GenerarCalendarioAsync(m.Admin, liga, default));
        var pa = await m.S.PartidosAsync(m.A, liga, default);
        Assert.Equal(new[] { 1, 1, 2, 2, 3, 3 }, pa.Select(x => x.Ronda).ToArray());
        Assert.Equal(6, pa.Select(x => new[] { x.LocalId, x.VisitanteId }.Order().ToArray()).Select(x => (x[0], x[1])).Distinct().Count());
        Assert.All(ps, p => Assert.Equal(3, pa.Count(x => x.LocalId == p || x.VisitanteId == p)));
        // dentro de cada ronda nadie juega dos veces
        foreach (var r in pa.GroupBy(x => x.Ronda)) Assert.Equal(4, r.SelectMany(x => new[] { x.LocalId, x.VisitanteId }).Distinct().Count());
        Assert.All(pa, x => Assert.Equal(("PROGRAMADO", null), (x.Estado, x.Resultado)));
        Assert.Equal("EN_CURSO", (await m.S.LigasAsync(m.A, m.Grupo, default)).Single().Estado);
        Assert.Equal("LIGA_EMPEZADA", (await Assert.ThrowsAsync<NegocioException>(() => m.S.GenerarCalendarioAsync(m.Admin, liga, default))).Codigo);
    }

    [Fact]
    public async Task Con_tres_participantes_uno_descansa_cada_ronda_y_se_alterna_la_localia_del_fijo()
    {
        var m = await Crear();
        var liga = await Liga(m);
        var ps = await Inscribir(m, liga, m.A, m.B, m.C);
        Assert.Equal(3, await m.S.GenerarCalendarioAsync(m.Admin, liga, default));
        var pa = await m.S.PartidosAsync(m.A, liga, default);
        Assert.Equal(new[] { 1, 2, 3 }, pa.Select(x => x.Ronda).ToArray());
        // El método del círculo del SQL original: ronda 1 (J0,J2→ el 1.º con el último) etc. Se comprueba el orden exacto.
        Assert.Equal(new[] { (ps[1], ps[2]), (ps[2], ps[0]), (ps[0], ps[1]) }, pa.Select(x => (x.LocalId, x.VisitanteId)).ToArray());
    }

    [Fact]
    public async Task El_calendario_exige_administrador_y_al_menos_dos_participantes()
    {
        var m = await Crear();
        var liga = await Liga(m);
        await Inscribir(m, liga, m.A);
        Assert.Equal("POCOS_PARTICIPANTES", (await Assert.ThrowsAsync<NegocioException>(() => m.S.GenerarCalendarioAsync(m.Admin, liga, default))).Codigo);
        await m.S.AgregarParticipanteAsync(m.Admin, liga, new("Otro", [m.B]), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.S.GenerarCalendarioAsync(m.A, liga, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.S.GenerarCalendarioAsync(m.Fuera, liga, default));
    }

    [Fact]
    public async Task Crear_un_partido_suelto_requiere_liga_en_curso_participantes_distintos_y_de_la_liga()
    {
        var m = await Crear();
        var liga = await Liga(m);
        var ps = await Inscribir(m, liga, m.A, m.B, m.C);
        await Assert.ThrowsAsync<NegocioException>(() => m.S.CrearPartidoAsync(m.Admin, liga, new(ps[0], ps[1], null, null), default));      // aún en borrador
        await m.S.GenerarCalendarioAsync(m.Admin, liga, default);
        var id = await m.S.CrearPartidoAsync(m.Admin, liga, new(ps[0], ps[1], null, "  Pista 2 "), default);
        var p = (await m.S.PartidosAsync(m.A, liga, default)).Single(x => x.Id == id);
        Assert.Equal(("PROPUESTO", "Pista 2", 3), (p.Estado, p.Lugar, p.Ronda));                                                         // ronda = la última
        var fecha = DateTimeOffset.UtcNow.AddDays(2);
        var id2 = await m.S.CrearPartidoAsync(m.Admin, liga, new(ps[1], ps[0], fecha, null), default);
        Assert.Equal("PROGRAMADO", (await m.S.PartidosAsync(m.A, liga, default)).Single(x => x.Id == id2).Estado);
        await Assert.ThrowsAsync<NegocioException>(() => m.S.CrearPartidoAsync(m.Admin, liga, new(ps[0], ps[0], null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.S.CrearPartidoAsync(m.Admin, liga, new(ps[0], Guid.NewGuid(), null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.S.CrearPartidoAsync(m.A, liga, new(ps[0], ps[1], null, null), default));       // no es admin
    }

    // ───────── Resultados y clasificación ─────────
    private static async Task<(Mundo M, Guid Liga, List<Guid> Ps, List<PartidoLigaDto> Pa)> LigaEnCurso(int sets = 2)
    {
        var m = await Crear();
        var liga = await Liga(m, sets: sets);
        var ps = await Inscribir(m, liga, m.A, m.B, m.C);
        await m.S.GenerarCalendarioAsync(m.Admin, liga, default);
        return (m, liga, ps, await m.S.PartidosAsync(m.Admin, liga, default));
    }

    [Fact]
    public async Task Registrar_un_resultado_decide_ganador_guarda_sets_y_tiebreak_y_se_refleja_en_la_liga()
    {
        var (m, liga, _, pa) = await LigaEnCurso();
        var g = await m.S.RegistrarResultadoAsync(m.Admin, pa[0].Id, new([new(6, 4, null, null), new(6, 7, 5, 7), new(6, 3, null, null)]), default);
        Assert.Equal("LOCAL", g);
        var p = (await m.S.PartidosAsync(m.A, liga, default)).Single(x => x.Id == pa[0].Id);
        Assert.Equal(("JUGADO", "LOCAL", "6-4 6-7 (5-7) 6-3"), (p.Estado, p.Ganador, p.Resultado));
        Assert.Equal(1, (await m.S.LigasAsync(m.A, m.Grupo, default)).Single().PartidosJugados);
        Assert.Equal("VISITANTE", await m.S.RegistrarResultadoAsync(m.Admin, pa[0].Id, new([new(2, 6, null, null), new(1, 6, null, null)]), default)); // se puede corregir
        Assert.Equal("2-6 1-6", (await m.S.PartidosAsync(m.A, liga, default)).Single(x => x.Id == pa[0].Id).Resultado);
    }

    [Theory]
    [InlineData(1, "Nº de sets")]                                // pocos sets
    [InlineData(4, "Nº de sets")]                                // demasiados
    public async Task El_numero_de_sets_debe_estar_entre_el_minimo_y_el_maximo(int n, string texto)
    {
        var (m, _, _, pa) = await LigaEnCurso();
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.S.RegistrarResultadoAsync(m.Admin, pa[0].Id, new(Enumerable.Range(0, n).Select(_ => new SetRequest(6, 4, null, null)).ToList()), default));
        Assert.Contains(texto, e.Message);
    }

    [Fact]
    public async Task Resultados_invalidos_se_rechazan_con_el_mensaje_original()
    {
        var (m, _, _, pa) = await LigaEnCurso();
        Task<string> Reg(params SetRequest[] s) => m.S.RegistrarResultadoAsync(m.Admin, pa[0].Id, new(s.ToList()), default);
        Assert.Contains("Set 2 no válido", (await Assert.ThrowsAsync<NegocioException>(() => Reg(new(6, 4, null, null), new(5, 5, null, null)))).Message);
        Assert.Contains("Set 1 no válido", (await Assert.ThrowsAsync<NegocioException>(() => Reg(new(100, 4, null, null), new(6, 4, null, null)))).Message);
        Assert.Contains("Ningún lado llega a 2", (await Assert.ThrowsAsync<NegocioException>(() => Reg(new(6, 4, null, null), new(4, 6, null, null)))).Message);
        Assert.Contains("ya estaba decidido antes del set 3", (await Assert.ThrowsAsync<NegocioException>(() => Reg(new(6, 4, null, null), new(6, 3, null, null), new(6, 1, null, null)))).Message);
    }

    [Fact]
    public async Task Quien_puede_registrar_el_admin_o_un_jugador_del_partido_mientras_esta_pendiente()
    {
        var (m, liga, ps, pa) = await LigaEnCurso();
        var p = pa[0];                                                                   // enfrenta a ps[1] (B) y ps[2] (C)
        var sets = new RegistrarResultadoRequest([new(6, 1, null, null), new(6, 1, null, null)]);
        await Assert.ThrowsAsync<NegocioException>(() => m.S.RegistrarResultadoAsync(m.D, p.Id, sets, default));      // miembro ajeno al partido
        await Assert.ThrowsAsync<NegocioException>(() => m.S.RegistrarResultadoAsync(m.A, p.Id, sets, default));      // A no juega este partido
        await Assert.ThrowsAsync<NegocioException>(() => m.S.RegistrarResultadoAsync(m.Fuera, p.Id, sets, default));
        await m.S.RegistrarResultadoAsync(m.B, p.Id, sets, default);                                                  // B sí juega
        // ya está JUGADO: el jugador no lo puede cambiar, el admin sí
        await Assert.ThrowsAsync<NegocioException>(() => m.S.RegistrarResultadoAsync(m.C, p.Id, sets, default));
        await m.S.RegistrarResultadoAsync(m.Admin, p.Id, sets, default);
        Assert.NotEmpty(await m.S.PartidosAsync(m.A, liga, default));
    }

    [Fact]
    public async Task No_se_registran_resultados_con_la_liga_en_borrador()
    {
        var m = await Crear();
        var liga = await Liga(m);
        await Inscribir(m, liga, m.A, m.B);
        // Sin calendario no hay partidos; se fuerza uno para comprobar la comprobación del estado de la liga.
        var ps = await m.Db.Participantes.Select(p => p.Id).ToListAsync();
        var pa = new Partido { Id = Guid.NewGuid(), LigaId = liga, LocalId = ps[0], VisitanteId = ps[1] };
        m.Db.Partidos.Add(pa); await m.Db.SaveChangesAsync();
        Assert.Equal("LIGA_NO_EN_CURSO", (await Assert.ThrowsAsync<NegocioException>(() => m.S.RegistrarResultadoAsync(m.Admin, pa.Id, new([new(6, 1, null, null), new(6, 1, null, null)]), default))).Codigo);
    }

    [Fact]
    public async Task La_clasificacion_suma_puntos_diferencias_y_ordena()
    {
        var (m, liga, ps, pa) = await LigaEnCurso();
        // pa: R1 ps1-ps2, R2 ps2-ps0, R3 ps0-ps1   (ps0=A, ps1=B, ps2=C)
        await m.S.RegistrarResultadoAsync(m.Admin, pa[0].Id, new([new(6, 4, null, null), new(6, 4, null, null)]), default);   // B gana a C 2-0 (12-8)
        await m.S.RegistrarResultadoAsync(m.Admin, pa[1].Id, new([new(6, 0, null, null), new(6, 0, null, null)]), default);   // C gana a A 2-0 (12-0)
        await m.S.RegistrarResultadoAsync(m.Admin, pa[2].Id, new([new(3, 6, null, null), new(6, 4, null, null), new(7, 5, null, null)]), default); // A gana a B 2-1
        var c = await m.S.ClasificacionAsync(m.A, liga, default);
        Assert.Equal(new[] { "J1", "J2", "J0" }, c.Select(x => x.Nombre).ToArray());          // todos con 3 puntos: desempata la diferencia de sets (+1 B, 0 C, −1 A)
        var b = c[0];
        Assert.Equal((2, 1, 1, 3, 2, 1, 3), (b.Pj, b.Pg, b.Pp, b.SetsFavor, b.SetsContra, b.DifSets, b.Puntos));
        Assert.Equal((27, 24, 3), (b.JuegosFavor, b.JuegosContra, b.DifJuegos));   // 12-8 ante C y 15-16 ante A
        Assert.Equal(new[] { 3, 3, 3 }, c.Select(x => x.Puntos).ToArray());
        Assert.All(c, x => Assert.Equal(2, x.Pj));
    }

    [Fact]
    public async Task Los_puntos_de_victoria_de_la_liga_multiplican_las_victorias()
    {
        var (m, liga, _, pa) = await LigaEnCurso();
        (await m.Db.Ligas.FindAsync(liga))!.PuntosVictoria = 2; await m.Db.SaveChangesAsync();
        await m.S.RegistrarResultadoAsync(m.Admin, pa[0].Id, new([new(6, 4, null, null), new(6, 4, null, null)]), default);
        Assert.Equal(2, (await m.S.ClasificacionAsync(m.A, liga, default)).Max(x => x.Puntos));
        Assert.Equal(3, (await m.S.ClasificacionAsync(m.A, liga, default)).Count);
    }

    // ───────── Puntos punto a punto ─────────
    [Fact]
    public async Task Guardar_puntos_valida_formato_estado_y_permisos_y_un_resultado_nuevo_los_borra()
    {
        var (m, _, _, pa) = await LigaEnCurso();
        var p = pa[0];                                                                   // B contra C
        await Assert.ThrowsAsync<NegocioException>(() => m.S.GuardarPuntosAsync(m.B, p.Id, "LLVV", default));          // sin resultado aún
        await m.S.RegistrarResultadoAsync(m.B, p.Id, new([new(6, 1, null, null), new(6, 1, null, null)]), default);
        foreach (var malo in new[] { null, "", "LLV", "LLXV", new string('L', 801) })
            await Assert.ThrowsAsync<NegocioException>(() => m.S.GuardarPuntosAsync(m.B, p.Id, malo, default));
        await Assert.ThrowsAsync<NegocioException>(() => m.S.GuardarPuntosAsync(m.A, p.Id, "LLVV", default));          // A no juega ese partido
        await m.S.GuardarPuntosAsync(m.B, p.Id, "LLLVVL", default);
        var fila = await m.Db.ResultadosPuntos.SingleAsync();
        Assert.Equal((4, 2, m.B), (fila.PuntosLocal, fila.PuntosVisitante, fila.RegistradoPor));
        await m.S.GuardarPuntosAsync(m.Admin, p.Id, "LLVV", default);                                                  // el admin puede y sustituye
        Assert.Equal((2, 2), ((await m.Db.ResultadosPuntos.SingleAsync()).PuntosLocal, (await m.Db.ResultadosPuntos.SingleAsync()).PuntosVisitante));
        await m.S.RegistrarResultadoAsync(m.Admin, p.Id, new([new(6, 2, null, null), new(6, 2, null, null)]), default);
        Assert.Empty(await m.Db.ResultadosPuntos.ToListAsync());                                                       // el resultado cambió: puntos obsoletos
    }

    // ───────── Pickleball (reglamento RFET) ─────────
    private static ReglasPickleball.Partido P(Guid l, Guid v, Lado g, params (int, int)[] juegos) => new(l, v, g, null, false, juegos);

    [Fact]
    public void Pickleball_puntua_2_1_y_resta_5_por_incidencia_injustificada()
    {
        var (a, b, c, d) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        var t = ReglasPickleball.Clasificar([(a, "A"), (b, "B"), (c, "C"), (d, "D")],
        [
            P(a, b, Lado.Local, (11, 5)),
            new(a, c, Lado.Local, Incidencia.Incomparecencia, false, []),
            new(a, d, Lado.Local, Incidencia.Abandono, true, [(2, 1)]),
        ], 1, 11).ToDictionary(f => f.Nombre);
        Assert.Equal((6, 1, -5, 1), (t["A"].Puntos, t["B"].Puntos, t["C"].Puntos, t["D"].Puntos));
        Assert.Equal((0, 11), (t["C"].JuegosFavor, t["C"].JuegosContra));   // W.O. = 11-0
        Assert.Equal((1, 11), (t["D"].JuegosFavor, t["D"].JuegosContra));   // abandono: se completa hasta 11
    }

    [Fact]
    public void Pickleball_desempata_por_el_enfrentamiento_directo_antes_que_por_la_diferencia_total()
    {
        var (a, b, c, d) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        var t = ReglasPickleball.Clasificar([(a, "A"), (b, "B"), (c, "C"), (d, "D")],
        [
            P(b, a, Lado.Local, (11, 9)),
            P(a, c, Lado.Local, (11, 0)), P(a, d, Lado.Local, (11, 0)),
            P(b, c, Lado.Local, (11, 9)), P(d, b, Lado.Local, (11, 9)),
            P(c, d, Lado.Local, (11, 9)),
        ], 1, 11);
        Assert.Equal(["B", "A"], t.Take(2).Select(f => f.Nombre));
    }

    [Fact]
    public void Pickleball_en_un_triple_empate_decide_la_diferencia_de_puntos_entre_los_empatados()
    {
        var (a, b, c) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        var t = ReglasPickleball.Clasificar([(a, "A"), (b, "B"), (c, "C")],
            [P(a, b, Lado.Local, (11, 9)), P(b, c, Lado.Local, (11, 2)), P(c, a, Lado.Local, (11, 7))], 1, 11);
        Assert.Equal(["B", "A", "C"], t.Select(f => f.Nombre));   // +7, -2, -5
    }

    [Fact]
    public async Task Pickleball_registra_un_no_presentado_y_solo_admite_15_o_21_a_un_juego()
    {
        var m = await Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.S.CrearAsync(m.Admin, m.Grupo, new("Liga", "PICKLEBALL", "INDIVIDUAL", 2, 15), default));
        var liga = await m.S.CrearAsync(m.Admin, m.Grupo, new("Liga", "PICKLEBALL", "INDIVIDUAL", 1, 15), default);
        await Inscribir(m, liga, m.A, m.B);
        await m.S.GenerarCalendarioAsync(m.Admin, liga, default);
        var p = Assert.Single(await m.S.PartidosAsync(m.Admin, liga, default));
        await m.S.RegistrarResultadoAsync(m.Admin, p.Id, new([], "INCOMPARECENCIA", "VISITANTE"), default);
        p = Assert.Single(await m.S.PartidosAsync(m.Admin, liga, default));
        Assert.Equal(("LOCAL", "INCOMPARECENCIA", false), (p.Ganador, p.Incidencia, p.IncidenciaJustificada));
        Assert.Equal([2, -5], (await m.S.ClasificacionAsync(m.Admin, liga, default)).Select(f => f.Puntos));
        Assert.Equal(15, Assert.Single(await m.S.LigasAsync(m.A, m.Grupo, default)).PuntosJuego);
    }
}
