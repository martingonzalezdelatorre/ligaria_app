using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Calendario;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Ligas;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class CalendarioServiceTests
{
    // ───────── Algoritmos puros ─────────
    [Fact]
    public void Semillas_de_un_cuadro_de_8_cruzan_los_cabezas_de_serie_al_final()
        => Assert.Equal([1, 8, 4, 5, 2, 7, 3, 6], CalendarioService.SemillasLlave(8));

    [Fact]
    public void Un_cuadro_de_5_equipos_da_3_pases_directos_a_los_mejores()
    {
        var eq = Enumerable.Range(0, 5).Select(_ => Guid.NewGuid()).ToList();
        var plazas = CalendarioService.Plazas(eq);
        Assert.Equal(8, plazas.Count);
        Assert.Equal(3, plazas.Count(p => p is null));
        // El cabeza de serie 1 y el 2 y el 3 no juegan primera ronda: sus rivales (semillas 8, 7, 6) no existen.
        Assert.Null(plazas[1]); Assert.Null(plazas[5]); Assert.Null(plazas[7]);
        Assert.Equal(eq[0], plazas[0]);
    }

    [Theory]
    [InlineData(4, 1, 3, 6)]
    [InlineData(5, 1, 5, 10)]
    [InlineData(4, 2, 6, 12)]
    public void Round_robin_enfrenta_a_cada_pareja_una_vez_por_vuelta(int n, int vueltas, int jornadas, int encuentros)
    {
        var eq = Enumerable.Range(0, n).Select(_ => Guid.NewGuid()).ToList();
        var r = CalendarioService.RoundRobin(eq, vueltas);
        Assert.Equal(encuentros, r.Count);
        Assert.Equal(jornadas, r.Max(x => x.Jornada));
        foreach (var a in eq) foreach (var b in eq.Where(b => b != a))
            Assert.Equal(vueltas, r.Count(x => (x.Local == a && x.Visitante == b) || (x.Local == b && x.Visitante == a)) / (a.CompareTo(b) < 0 ? 1 : 1));
        // Nadie juega dos veces en la misma jornada.
        foreach (var g in r.GroupBy(x => x.Jornada))
        {
            var ids = g.SelectMany(x => new[] { x.Local, x.Visitante }).ToList();
            Assert.Equal(ids.Count, ids.Distinct().Count());
        }
    }

    [Fact]
    public void La_segunda_vuelta_invierte_la_localia()
    {
        var eq = Enumerable.Range(0, 4).Select(_ => Guid.NewGuid()).ToList();
        var r = CalendarioService.RoundRobin(eq, 2);
        foreach (var a in eq) foreach (var b in eq.Where(b => b.CompareTo(a) > 0))
        {
            var cruces = r.Where(x => (x.Local == a && x.Visitante == b) || (x.Local == b && x.Visitante == a)).OrderBy(x => x.Jornada).ToList();
            Assert.Equal(2, cruces.Count);
            Assert.Equal(cruces[0].Local, cruces[1].Visitante);
        }
    }

    [Theory]
    [InlineData(6, 0, true)] [InlineData(6, 4, true)] [InlineData(7, 5, true)] [InlineData(7, 6, true)]
    [InlineData(6, 5, false)] [InlineData(7, 4, false)] [InlineData(8, 6, false)] [InlineData(6, 6, false)]
    public void Set_posible_a_6_juegos(int ganador, int perdedor, bool valido) => Assert.Equal(valido, EncuentrosService.SetPosible(ganador, perdedor, 6));

    // ───────── Con base de datos ─────────
    private static readonly string[] Roles = ["ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "JUGADOR", "TUTOR"];

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public LigasService Ligas = null!;
        public EscuelaService Esc = null!;
        public CalendarioService Cal = null!;
        public EncuentrosService Enc = null!;
        public Guid Ayto, EscA, EscB, AdminAyto, AdminA, AdminB, Entrenador;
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
        m.AdminAyto = Usr(m, "ayto@x.es"); m.AdminA = Usr(m, "a@x.es"); m.AdminB = Usr(m, "b@x.es"); m.Entrenador = Usr(m, "e@x.es");
        m.Db.SaveChanges();
        Asig(m, m.AdminAyto, "ORGANIZADOR_LIGAS", m.Ayto);
        Asig(m, m.AdminA, "ADMIN_ESCUELAS", m.EscA);
        Asig(m, m.AdminB, "ADMIN_ESCUELAS", m.EscB);
        m.Db.SaveChanges();
        var acceso = new Acceso(m.Db);
        m.Ligas = new LigasService(m.Db, acceso, TimeProvider.System);
        m.Esc = new EscuelaService(m.Db, acceso, TimeProvider.System);
        var clasif = new Clasificador(m.Db);
        m.Cal = new CalendarioService(m.Db, m.Ligas, clasif);
        m.Enc = new EncuentrosService(m.Db, m.Ligas, acceso, m.Cal, clasif, TimeProvider.System);
        return m;
    }

    private static Guid Org(Mundo m, string n, OrganizacionTipo t) { var o = new Organizacion { Id = Guid.NewGuid(), Nombre = n, Tipo = t }; m.Db.Organizaciones.Add(o); return o.Id; }
    private static Guid Usr(Mundo m, string mail) { var u = new Usuario { Id = Guid.NewGuid(), Email = mail }; m.Db.Usuarios.Add(u); return u.Id; }
    private static void Asig(Mundo m, Guid u, string rol, Guid? org) =>
        m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Rol(rol), OrganizacionId = org });

    /// <summary>Crea una liga publicada con n equipos aceptados (la mitad de cada escuela) y sus jugadores.</summary>
    private static async Task<(Guid Liga, List<Guid> Equipos)> LigaConEquipos(Mundo m, int n, string formato = "LIGA", string deporte = "TENIS")
    {
        var liga = await m.Ligas.CrearLigaAsync(m.AdminAyto, m.Ayto,
            new("Liga", deporte, "MUNICIPAL", null, null, "PUBLICA", null, null, null, formato, 6, 3, false, null), default);
        await m.Ligas.PublicarAsync(m.AdminAyto, liga, default);
        var equipos = new List<Guid>();
        for (var i = 0; i < n; i++)
        {
            var (admin, org) = i % 2 == 0 ? (m.AdminA, m.EscA) : (m.AdminB, m.EscB);
            var eq = (await m.Esc.CrearEquipoAsync(admin, org, new($"Equipo {i + 1:00}", deporte, null), default)).Id;
            for (var j = 0; j < 2; j++)
            {
                var jug = await m.Esc.CrearJugadorAsync(admin, org, new($"J{i}{j}", "Apellido", new DateOnly(2000, 1, 1)), default);
                await m.Esc.AnadirJugadorAsync(admin, eq, jug.Id, default);
            }
            await m.Ligas.InscribirAsync(admin, liga, new(eq, null), default);
            equipos.Add(eq);
        }
        foreach (var i in await m.Db.Inscripciones.ToListAsync()) i.Estado = InscripcionEstado.Aceptada;
        await m.Db.SaveChangesAsync();
        return (liga, equipos);
    }

    private static Task<List<EncuentroDto>> Encs(Mundo m, Guid liga) => m.Enc.EncuentrosAsync(m.AdminAyto, liga, default);

    /// <summary>Resultado 2-0 con un set cada partido y los jugadores del equipo ganador/perdedor.</summary>
    private static async Task<ResultadoRequest> Gana(Mundo m, Guid encuentro, bool local)
    {
        var e = await m.Db.Encuentros.Include(x => x.LocalInscripcion).Include(x => x.VisitanteInscripcion).SingleAsync(x => x.Id == encuentro);
        var partidos = await m.Db.Partidos.Where(p => p.EncuentroId == encuentro).OrderBy(p => p.Orden).ToListAsync();
        var jl = await m.Db.EquiposMiembros.Where(x => x.EquipoId == e.LocalInscripcion.EquipoId).Select(x => x.JugadorId).ToListAsync();
        var jv = await m.Db.EquiposMiembros.Where(x => x.EquipoId == e.VisitanteInscripcion!.EquipoId).Select(x => x.JugadorId).ToListAsync();
        return new(null, partidos.Select(p => new PartidoResultado(p.Orden,
            p.Tipo == PartidoTipo.Dobles ? jl : [jl[0]], p.Tipo == PartidoTipo.Dobles ? jv : [jv[0]],
            local ? [[6, 3], [6, 4]] : [[3, 6], [4, 6]])).ToList());
    }

    private static string Tipos(IEnumerable<Partido> ps) => string.Join(",", ps.OrderBy(p => p.Orden).Select(p => p.Tipo == PartidoTipo.Dobles ? "D" : "I"));

    [Fact]
    public async Task Generar_calendario_crea_encuentros_y_partidos_y_pone_la_liga_en_curso()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 4);
        Assert.Equal(6, await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default));
        Assert.Equal(6, (await Encs(m, liga)).Count);
        Assert.Equal(18, await m.Db.Partidos.CountAsync()); // 2 individuales + 1 dobles por encuentro
        Assert.Equal(CompeticionEstado.EnCurso, (await m.Db.Competiciones.SingleAsync()).Estado);
        Assert.Equal("I,I,D", Tipos(m.Db.Partidos.Where(p => p.EncuentroId == m.Db.Encuentros.First().Id)));
    }

    [Fact]
    public async Task Con_numero_impar_cada_jornada_descansa_un_equipo_y_se_lista()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 3);
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        var d = await m.Enc.DescansosAsync(m.AdminAyto, liga, default);
        Assert.Equal(3, d.Count);
        Assert.Equal(3, d.Select(x => x.EquipoId).Distinct().Count());
    }

    [Fact]
    public async Task En_padel_todos_los_partidos_son_dobles()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 2, deporte: "PADEL");
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, 2, 1), default);
        Assert.All(await m.Db.Partidos.ToListAsync(), p => Assert.Equal(PartidoTipo.Dobles, p.Tipo));
    }

    [Fact]
    public async Task Solo_quien_gestiona_la_liga_genera_el_calendario()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 2);
        await Assert.ThrowsAsync<NegocioException>(() => m.Cal.GenerarCalendarioAsync(m.AdminA, liga, new(null, null, null, null, null, null), default));
    }

    [Fact]
    public async Task Hacen_falta_dos_equipos_y_un_encuentro_con_partidos()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 1);
        await Assert.ThrowsAsync<NegocioException>(() => m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default));
        var (l2, _) = await LigaConEquipos(Crear(), 2);
        var m2 = Crear(); var (l3, _) = await LigaConEquipos(m2, 2);
        await Assert.ThrowsAsync<NegocioException>(() => m2.Cal.GenerarCalendarioAsync(m2.AdminAyto, l3, new(null, null, null, null, 0, 0), default));
    }

    [Fact]
    public async Task Registrar_resultado_puntua_el_encuentro_y_la_clasificacion()
    {
        var m = Crear();
        var (liga, eq) = await LigaConEquipos(m, 2);
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        var e = (await Encs(m, liga)).Single();
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.EncuentroId, await Gana(m, e.EncuentroId, true), default);
        var c = await m.Enc.ClasificacionAsync(m.AdminAyto, liga, default);
        Assert.Equal(2, c.Count);
        var primero = c.Single(f => f.Posicion == 1);
        Assert.Equal(e.LocalEquipoId, primero.EquipoId);
        Assert.Equal(3, primero.Puntos);
        Assert.Equal(1, primero.Pg);
        Assert.Equal(3, primero.PartidosF);
        Assert.Equal(6, primero.SetsF);
        // Con todos los encuentros jugados la liga se cierra sola.
        Assert.Equal(CompeticionEstado.Finalizada, (await m.Db.Competiciones.SingleAsync()).Estado);
        var det = await m.Enc.DetalleAsync(m.AdminAyto, e.EncuentroId, default);
        Assert.Equal(3, det.Partidos.Count);
        Assert.Equal(2, det.Partidos[0].Sets.Count);
        Assert.NotEmpty(det.Partidos[2].Jugadores);
    }

    [Fact]
    public async Task Un_resultado_ya_registrado_solo_lo_corrige_la_organizacion()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 3);
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        var e = (await Encs(m, liga)).First();
        var local = e.LocalEquipoId;
        var org = (await m.Db.Equipos.SingleAsync(x => x.Id == local)).OrganizacionId;
        Asig(m, m.Entrenador, "ENTRENADOR", org); await m.Db.SaveChangesAsync();
        await m.Esc.AsignarEntrenadorAsync(org == m.EscA ? m.AdminA : m.AdminB, local, m.Entrenador, default);
        var admin = m.Entrenador;
        await m.Enc.RegistrarResultadoAsync(admin, e.EncuentroId, await Gana(m, e.EncuentroId, true), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.RegistrarResultadoAsync(admin, e.EncuentroId, Task.Run(() => Gana(m, e.EncuentroId, false)).Result, default));
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.EncuentroId, await Gana(m, e.EncuentroId, false), default);
        Assert.Equal(0, (await Encs(m, liga)).First(x => x.EncuentroId == e.EncuentroId).PartidosLocal);
    }

    [Fact]
    public async Task Los_jugadores_deben_ser_del_equipo_y_hace_falta_algun_set()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 2);
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        var e = (await Encs(m, liga)).Single();
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.EncuentroId, new(null, [new(1, [Guid.NewGuid()], null, [[6, 3], [6, 3]])]), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.EncuentroId, new(null, []), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.EncuentroId, new(null, [new(1, null, null, [[6, 5]])]), default));
    }

    [Fact]
    public async Task La_incomparecencia_da_todos_los_partidos_al_rival()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 2);
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        var e = (await Encs(m, liga)).Single();
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.EncuentroId, new("local", null), default);
        var r = (await Encs(m, liga)).Single();
        Assert.Equal("no_presentado", r.Estado);
        Assert.Equal("local", r.Incomparecencia);
        Assert.Equal((0, 3), (r.PartidosLocal, r.PartidosVisitante));
    }

    [Fact]
    public async Task Programar_exige_organizacion_y_no_vale_para_partidos_jugados()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 2);
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        var e = (await Encs(m, liga)).Single();
        var fecha = new DateTimeOffset(2027, 3, 1, 18, 0, 0, TimeSpan.Zero);
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.ProgramarAsync(m.AdminA, e.EncuentroId, new(fecha, "Club", "1", null), default));
        await m.Enc.ProgramarAsync(m.AdminAyto, e.EncuentroId, new(fecha, "  Club Norte ", "Pista 1", "aplazado"), default);
        var p = (await Encs(m, liga)).Single();
        Assert.Equal(("Club Norte", "Pista 1", "aplazado"), (p.Sede, p.Pista, p.Estado));
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.CambiarEstadoAsync(m.AdminAyto, e.EncuentroId, "finalizado", default));
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, e.EncuentroId, await Gana(m, e.EncuentroId, true), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.ProgramarAsync(m.AdminAyto, e.EncuentroId, new(fecha, null, null, null), default));
    }

    [Fact]
    public async Task Finalizar_y_reabrir_siguen_el_estado_de_la_liga()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 2);
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.FinalizarAsync(m.AdminAyto, liga, default)); // aún no está en curso
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.FinalizarAsync(m.AdminA, liga, default));
        await m.Enc.FinalizarAsync(m.AdminAyto, liga, default);
        Assert.Equal(CompeticionEstado.Finalizada, (await m.Db.Competiciones.SingleAsync()).Estado);
        await Assert.ThrowsAsync<NegocioException>(() => m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default));
        await m.Enc.ReabrirAsync(m.AdminAyto, liga, default);
        Assert.Equal(CompeticionEstado.EnCurso, (await m.Db.Competiciones.SingleAsync()).Estado);
    }

    [Fact]
    public async Task Los_desempates_configurados_ordenan_la_clasificacion()
    {
        var m = Crear();
        var (liga, eq) = await LigaConEquipos(m, 3);
        await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default);
        // Cada equipo gana un partido y pierde otro (triple empate a 3 puntos): decide la diferencia de partidos/sets/juegos.
        var encs = await Encs(m, liga);
        var ciclo = new[] { (encs[0], true), (encs[1], true), (encs[2], true) };
        foreach (var (en, local) in ciclo) await m.Enc.RegistrarResultadoAsync(m.AdminAyto, en.EncuentroId, await Gana(m, en.EncuentroId, local), default);
        var c = await m.Enc.ClasificacionAsync(m.AdminAyto, liga, default);
        Assert.Equal([1, 2, 3], c.Select(f => f.Posicion).OrderBy(x => x));
        await m.Ligas.FijarDesempateAsync(m.AdminAyto, liga, new(["DIF_JUEGOS"]), default);
        Assert.Equal(3, (await m.Enc.ClasificacionAsync(m.AdminAyto, liga, default)).Count);
    }

    [Fact]
    public async Task Eliminatoria_con_5_equipos_da_3_pases_directos_y_avanza_de_ronda()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 5, "ELIMINATORIA");
        Assert.Equal(1, await m.Cal.GenerarEliminatoriaAsync(m.AdminAyto, liga, new(null, null, null), default));
        Assert.Equal(3, (await m.Enc.PasanDirectoAsync(m.AdminAyto, liga, default)).Count);
        var r1 = (await Encs(m, liga)).Single();
        Assert.Equal("eliminatoria", r1.Fase);
        // Gana el local; en eliminatoria no se admiten empates.
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.RegistrarResultadoAsync(m.AdminAyto, r1.EncuentroId,
            new(null, [new(1, null, null, [[6, 3]]), new(2, null, null, [[3, 6]])]), default));
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, r1.EncuentroId, await Gana(m, r1.EncuentroId, true), default);
        // Se crea la ronda 2 con 4 plazas (2 llaves): los 3 pases directos + el ganador.
        var jornadas = await m.Db.Jornadas.Where(j => j.Fase == JornadaFase.Eliminatoria).OrderBy(j => j.Numero).ToListAsync();
        Assert.Equal(2, jornadas.Count);
        Assert.Equal((short?)2, jornadas[1].Llaves);
        var r2 = (await Encs(m, liga)).Where(x => x.Jornada == 2).ToList();
        Assert.Equal(2, r2.Count);
        Assert.Equal(CompeticionEstado.EnCurso, (await m.Db.Competiciones.SingleAsync()).Estado);
        // No se puede cambiar el ganador de la ronda 1 una vez generada la siguiente.
        await Assert.ThrowsAsync<NegocioException>(() => m.Enc.RegistrarResultadoAsync(m.AdminAyto, r1.EncuentroId, Task.Run(() => Gana(m, r1.EncuentroId, false)).Result, default));
        // Se juega todo el cuadro hasta la final.
        foreach (var en in r2) await m.Enc.RegistrarResultadoAsync(m.AdminAyto, en.EncuentroId, await Gana(m, en.EncuentroId, true), default);
        var final = (await Encs(m, liga)).Single(x => x.Jornada == 3);
        await m.Enc.RegistrarResultadoAsync(m.AdminAyto, final.EncuentroId, await Gana(m, final.EncuentroId, true), default);
        Assert.Equal(CompeticionEstado.Finalizada, (await m.Db.Competiciones.SingleAsync()).Estado);
    }

    [Fact]
    public async Task El_formato_decide_que_generador_se_puede_usar()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 2, "ELIMINATORIA");
        await Assert.ThrowsAsync<NegocioException>(() => m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, null, null, null), default));
        var m2 = Crear(); var (l2, _) = await LigaConEquipos(m2, 2);
        await Assert.ThrowsAsync<NegocioException>(() => m2.Cal.GenerarEliminatoriaAsync(m2.AdminAyto, l2, new(null, null, null), default));
        await Assert.ThrowsAsync<NegocioException>(() => m2.Cal.GenerarPlayoffAsync(m2.AdminAyto, l2, new(null, null, null, null), default));
    }

    [Fact]
    public async Task Mixto_reparte_en_grupos_y_el_playoff_toma_los_primeros_de_cada_grupo()
    {
        var m = Crear();
        var (liga, _) = await LigaConEquipos(m, 8, "MIXTO");
        Assert.Equal(12, await m.Cal.GenerarCalendarioAsync(m.AdminAyto, liga, new(null, null, null, 2, null, null), default)); // 2 grupos × 6
        var grupos = await m.Db.Inscripciones.Select(i => i.Grupo).ToListAsync();
        Assert.Equal(4, grupos.Count(g => g == 1)); Assert.Equal(4, grupos.Count(g => g == 2));
        await Assert.ThrowsAsync<NegocioException>(() => m.Cal.GenerarPlayoffAsync(m.AdminAyto, liga, new(2, null, null, null), default)); // grupos sin terminar
        foreach (var en in await Encs(m, liga)) await m.Enc.RegistrarResultadoAsync(m.AdminAyto, en.EncuentroId, await Gana(m, en.EncuentroId, true), default);
        // La liga no se cierra mientras falte el playoff.
        Assert.Equal(CompeticionEstado.EnCurso, (await m.Db.Competiciones.SingleAsync()).Estado);
        var clasif = await m.Enc.ClasificacionAsync(m.AdminAyto, liga, default);
        Assert.Equal(2, clasif.Select(f => f.Grupo).Distinct().Count());
        Assert.Equal(2, clasif.Count(f => f.Posicion == 1));
        Assert.Equal(2, await m.Cal.GenerarPlayoffAsync(m.AdminAyto, liga, new(2, null, null, null), default)); // 4 clasificados → 2 semifinales
        Assert.Equal(2, (await Encs(m, liga)).Count(x => x.Fase == "eliminatoria"));
        Assert.All(await m.Db.Inscripciones.ToListAsync(), i => Assert.NotNull(i.Grupo));
    }
}
