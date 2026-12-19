using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Familia;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

public class FamiliaServiceTests
{
    private static readonly string[] Roles = ["ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "JUGADOR", "TUTOR"];

    private sealed class Notificador : IInvitacionFamiliaNotifier
    {
        public List<(string Email, string? Nombre, string Escuela, string[] Hijos)> Enviados = [];
        public bool Falla;
        public Task<bool> EnviarAsync(string email, string? nombre, string escuela, IReadOnlyList<string> hijos, CancellationToken ct)
        { if (!Falla) Enviados.Add((email, nombre, escuela, [.. hijos])); return Task.FromResult(!Falla); }
    }

    private sealed class Mundo
    {
        public LigariaIaDbContext Db = null!;
        public FamiliaService Svc = null!;
        public EscuelaService Esc = null!;
        public Notificador Mail = new();
        public Guid EscA, EscB, AdminA, AdminB, Madre, Ajeno;
        public short Rol(string c) => Db.Roles.Single(r => r.Codigo == c).Id;
    }

    private static Mundo Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var m = new Mundo { Db = new LigariaIaDbContext(o) };
        short id = 1;
        foreach (var c in Roles) m.Db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        m.EscA = Org(m, "Escuela A"); m.EscB = Org(m, "Escuela B");
        m.AdminA = Usr(m, "a@x.es"); m.AdminB = Usr(m, "b@x.es"); m.Madre = Usr(m, "madre@x.es"); m.Ajeno = Usr(m, "ajeno@x.es");
        m.Db.SaveChanges();
        Asig(m, m.AdminA, "ADMIN_ESCUELAS", m.EscA); Asig(m, m.AdminB, "ADMIN_ESCUELAS", m.EscB);
        m.Db.SaveChanges();
        var acceso = new Acceso(m.Db);
        m.Svc = new FamiliaService(m.Db, acceso, m.Mail, TimeProvider.System);
        m.Esc = new EscuelaService(m.Db, acceso, TimeProvider.System);
        return m;
    }

    private static Guid Org(Mundo m, string n) { var o = new Organizacion { Id = Guid.NewGuid(), Nombre = n, Tipo = OrganizacionTipo.Escuela }; m.Db.Organizaciones.Add(o); return o.Id; }
    private static Guid Usr(Mundo m, string mail) { var u = new Usuario { Id = Guid.NewGuid(), Email = mail }; m.Db.Usuarios.Add(u); return u.Id; }
    private static void Asig(Mundo m, Guid u, string rol, Guid org) =>
        m.Db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = u, RolId = m.Rol(rol), OrganizacionId = org });

    private static TutorNuevoRequest Tutor(string mail = "madre@x.es", string nombre = "Marta", string par = "Madre") => new(nombre, par, mail, "600111222");
    private static readonly DateOnly Nino = new(2016, 4, 4);

    [Fact]
    public async Task Un_jugador_no_admite_un_tercer_tutor()
    {
        var m = Crear();
        var id = await m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Pablo", null, Nino, [Tutor(), Tutor("padre@x.es")]), default);
        var ex = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirTutorAsync(m.AdminA, id, Tutor("abuela@x.es"), default));
        Assert.Contains("máximo", ex.Message);
        await Assert.ThrowsAsync<NegocioException>(() => m.Esc.InvitarAsync(m.AdminA, m.EscA, new("abuela@x.es", "TUTOR", id), default));
        await m.Esc.InvitarAsync(m.AdminA, m.EscA, new("padre@x.es", "TUTOR", id), default); // repetir uno que ya está sí se puede
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA,
            new("Ana", null, Nino, [Tutor("u@x.es"), Tutor("d@x.es"), Tutor("t@x.es")]), default));
    }

    [Fact]
    public async Task Alta_de_jugador_con_tutor_con_cuenta_lo_vincula_al_momento()
    {
        var m = Crear();
        var id = await m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Pablo", "García", Nino, [Tutor()]), default);
        var t = Assert.Single(await m.Db.TutoresJugador.ToListAsync());
        Assert.Equal((m.Madre, id, "Madre"), (t.TutorUsuarioId, t.JugadorId, t.Parentesco));
        Assert.True(await m.Db.AsignacionesRol.AnyAsync(a => a.UsuarioId == m.Madre && a.OrganizacionId == m.EscA && a.Rol.Codigo == "TUTOR"));
        Assert.Equal("600111222", (await m.Db.Usuarios.FindAsync(m.Madre))!.Telefono);
        var l = await m.Svc.TutoresDeAsync(m.AdminA, [id], default);
        Assert.Equal("vinculado", Assert.Single(l).Estado);
    }

    [Fact]
    public async Task Tutor_sin_cuenta_queda_pendiente_y_se_edita_hasta_que_se_registre()
    {
        var m = Crear();
        var id = await m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Pablo", null, Nino, [Tutor("padre@x.es", "Pedro", "Padre")]), default);
        var p = Assert.Single(await m.Svc.TutoresDeAsync(m.AdminA, [id], default));
        Assert.Equal(("pendiente", "Pedro", "padre@x.es", "Padre"), (p.Estado, p.Nombre, p.Email, p.Parentesco));
        Assert.Equal("pendiente", await m.Svc.EditarTutorPendienteAsync(m.AdminA, id, new("padre@x.es", Tutor("padre2@x.es", "Pedro G.", "Tutor legal")), default));
        Assert.Equal("padre2@x.es", Assert.Single(await m.Svc.TutoresDeAsync(m.AdminA, [id], default)).Email);
        // El nuevo correo ya tiene cuenta: se vincula al momento y deja de estar pendiente.
        Assert.Equal("vinculado", await m.Svc.EditarTutorPendienteAsync(m.AdminA, id, new("padre2@x.es", Tutor("madre@x.es")), default));
        Assert.Equal("vinculado", Assert.Single(await m.Svc.TutoresDeAsync(m.AdminA, [id], default)).Estado);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EditarTutorPendienteAsync(m.AdminA, id, new("padre2@x.es", Tutor("x@x.es")), default));
    }

    [Fact]
    public async Task No_se_asocia_dos_veces_a_la_misma_persona_y_el_alta_es_todo_o_nada()
    {
        var m = Crear();
        var id = await m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Pablo", null, Nino, null), default);
        Assert.Equal("vinculado", await m.Svc.AnadirTutorAsync(m.AdminA, id, Tutor(), default));
        var e = await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirTutorAsync(m.AdminA, id, Tutor("MADRE@x.es"), default));
        Assert.Equal(409, e.Status);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirTutorAsync(m.AdminA, id, Tutor("no-es-correo"), default));
        var antes = await m.Db.Jugadores.CountAsync();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Ana", null, Nino, [Tutor("a1@x.es"), Tutor("a1@x.es")]), default));
        Assert.Equal(antes, await m.Db.Jugadores.AsNoTracking().CountAsync()); // nada se guardó: lanzó antes de SaveChanges
    }

    [Fact]
    public async Task Solo_la_escuela_del_jugador_gestiona_y_ve_a_sus_tutores()
    {
        var m = Crear();
        var id = await m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Pablo", null, Nino, [Tutor("padre@x.es")]), default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirTutorAsync(m.AdminB, id, Tutor("x@x.es"), default));
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.CrearJugadorConTutoresAsync(m.AdminB, m.EscA, new("X", null, Nino, null), default));
        Assert.Empty(await m.Svc.TutoresDeAsync(m.AdminB, [id], default));
        Assert.Empty(await m.Svc.TutoresDeAsync(m.Ajeno, [id], default));
    }

    [Fact]
    public async Task Las_invitaciones_solo_salen_a_los_pendientes_de_la_organizacion()
    {
        var m = Crear();
        await m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Pablo", "García", Nino, [Tutor("padre@x.es", "Pedro", "Padre"), Tutor("madre@x.es")]), default);
        await m.Svc.CrearJugadorConTutoresAsync(m.AdminA, m.EscA, new("Lucía", "García", Nino, [Tutor("padre@x.es", "Pedro", "Padre")]), default);
        var r = await m.Svc.EnviarInvitacionesAsync(m.AdminA, m.EscA, ["padre@x.es", "MADRE@x.es", "otro@x.es"], default);
        Assert.True(r.Ok);
        var env = Assert.Single(m.Mail.Enviados); // la madre ya tiene cuenta: no se le envía nada
        Assert.Equal(("padre@x.es", "Pedro", "Escuela A"), (env.Email, env.Nombre, env.Escuela));
        Assert.Equal(["Lucía García", "Pablo García"], env.Hijos.Order().ToArray());
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EnviarInvitacionesAsync(m.AdminB, m.EscA, ["padre@x.es"], default));
        m.Mail.Falla = true;
        var f = await m.Svc.EnviarInvitacionesAsync(m.AdminA, m.EscA, ["padre@x.es"], default);
        Assert.False(f.Ok); Assert.Equal(["padre@x.es"], f.Fallidos);
    }

    [Fact]
    public async Task Un_tutor_anade_edita_y_borra_a_sus_hijos_con_las_reglas_de_la_escuela()
    {
        var m = Crear();
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirHijoAsync(m.Madre, m.EscA, new("Pablo", "G", Nino, "Madre"), default)); // aún no es tutor de esta escuela
        Asig(m, m.Madre, "TUTOR", m.EscA); await m.Db.SaveChangesAsync();
        var id = await m.Svc.AnadirHijoAsync(m.Madre, m.EscA, new(" Pablo ", "García", Nino, "Madre"), default);
        Assert.Equal("Pablo", (await m.Db.Jugadores.FindAsync(id))!.Nombre);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirHijoAsync(m.Madre, m.EscA, new("pablo", "GARCÍA", Nino, null), default)); // duplicado
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirHijoAsync(m.Madre, m.EscA, new("Adulto", null, new DateOnly(1990, 1, 1), null), default)); // mayor de edad
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.AnadirHijoAsync(m.Madre, m.EscA, new("Futuro", null, DateOnly.FromDateTime(DateTime.UtcNow).AddDays(2), null), default));
        await m.Svc.EditarHijoAsync(m.Madre, id, new("Pablito", "García", Nino, null), default);
        Assert.Equal("Pablito", (await m.Svc.MisFichasAsync(m.Madre, default)).Single().Nombre);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EditarHijoAsync(m.Ajeno, id, new("X", null, Nino, null), default));
        await m.Svc.EditarHijoAsync(m.Madre, id, new("Pablito", "García", Nino, null, "MASCULINO", " Avanzado ", "ZURDO"), default);
        var ficha = (await m.Svc.MisFichasAsync(m.Madre, default)).Single(f => f.JugadorId == id);
        Assert.Equal(("MASCULINO", "Avanzado", "ZURDO"), (ficha.Genero, ficha.Nivel, ficha.ManoDominante));
        await m.Svc.EditarHijoAsync(m.Madre, id, new("Pablito", "García", Nino, null), default); // null: no se tocan
        Assert.Equal("ZURDO", (await m.Svc.MisFichasAsync(m.Madre, default)).Single(f => f.JugadorId == id).ManoDominante);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EditarHijoAsync(m.Madre, id, new("Pablito", "García", Nino, null, "XX"), default));
        await m.Svc.EditarHijoAsync(m.Madre, id, new("Pablito", "García", Nino, null, "", "", ""), default); // vacío: se borran
        Assert.Null((await m.Svc.MisFichasAsync(m.Madre, default)).Single(f => f.JugadorId == id).Nivel);
        await m.Svc.BorrarHijoAsync(m.Madre, id, default);
        Assert.Empty(await m.Svc.MisFichasAsync(m.Madre, default));
    }

    [Fact]
    public async Task Con_el_hijo_en_un_equipo_la_fecha_la_cambia_la_escuela_y_la_ficha_no_se_borra()
    {
        var m = Crear();
        Asig(m, m.Madre, "TUTOR", m.EscA); await m.Db.SaveChangesAsync();
        var id = await m.Svc.AnadirHijoAsync(m.Madre, m.EscA, new("Pablo", "García", Nino, "Madre"), default);
        var eq = (await m.Esc.CrearEquipoAsync(m.AdminA, m.EscA, new("Alevín", "TENIS", null), default)).Id;
        await m.Esc.AnadirJugadorAsync(m.AdminA, eq, id, default);
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.EditarHijoAsync(m.Madre, id, new("Pablo", "García", Nino.AddYears(1), null), default));
        await m.Svc.EditarHijoAsync(m.Madre, id, new("Pablo", "García R.", Nino, null), default); // el resto sí
        await Assert.ThrowsAsync<NegocioException>(() => m.Svc.BorrarHijoAsync(m.Madre, id, default));
    }

    [Fact]
    public async Task Mis_equipos_fichas_y_jugadores_reflejan_mi_relacion()
    {
        var m = Crear();
        Asig(m, m.Madre, "TUTOR", m.EscA); await m.Db.SaveChangesAsync();
        var hijo = await m.Svc.AnadirHijoAsync(m.Madre, m.EscA, new("Pablo", "García", Nino, "Madre"), default);
        var eq = (await m.Esc.CrearEquipoAsync(m.AdminA, m.EscA, new("Alevín", "TENIS", null), default)).Id;
        await m.Esc.AnadirJugadorAsync(m.AdminA, eq, hijo, default);
        var e = Assert.Single(await m.Svc.MisEquiposAsync(m.Madre, default));
        Assert.Equal(("Alevín", "Escuela A", "tutor", (Guid?)null), (e.Equipo, e.Organizacion, e.Rol, e.CompeticionId));
        var f = Assert.Single(await m.Svc.MisFichasAsync(m.Madre, default));
        Assert.Equal(("tutor", "Escuela A"), (f.Relacion, f.Organizacion));
        var j = Assert.Single(await m.Svc.MisJugadoresPorEquipoAsync(m.Madre, default));
        Assert.Equal((eq, hijo), (j.EquipoId, j.JugadorId));
        Assert.Empty(await m.Svc.MisEquiposAsync(m.Ajeno, default));
        Assert.Empty(await m.Svc.MisFichasAsync(m.Ajeno, default));
    }
}
