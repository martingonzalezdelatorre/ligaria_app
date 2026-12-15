using Xunit;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Application.Auth;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Security;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.Ligariaia.Services.Tests;

/// <summary>Una invitación solo se aplica en el alta si llega con el token del correo: demuestra que quien se registra es dueño del buzón.</summary>
public class InvitacionTokenTests
{
    private const string Clave = "una-clave-de-prueba-de-al-menos-32-caracteres!!";
    private static HmacInvitacionTokens Tokens(string clave = Clave) => new(Options.Create(new JwtOptions { Key = clave }));

    private sealed class FakeToken : ITokenService
    {
        public AccessToken Create(Usuario usuario, IEnumerable<string> roles) => new("jwt-" + usuario.Email, DateTimeOffset.UtcNow.AddHours(1));
    }
    private sealed class FakeReset : IPasswordResetNotifier
    {
        public Task EnviarAsync(Usuario usuario, string token, CancellationToken ct) => Task.CompletedTask;
    }
    private sealed class FakeInvitaciones : IInvitacionNotifier
    {
        public List<(string Email, string Escuela, string Descripcion)> Enviadas { get; } = [];
        public Task<bool> EnviarAsync(string email, string escuela, string descripcion, CancellationToken ct) { Enviadas.Add((email, escuela, descripcion)); return Task.FromResult(true); }
    }

    private static (LigariaIaDbContext Db, AuthService Auth, Guid Org) Mundo()
    {
        var db = new LigariaIaDbContext(new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options);
        short id = 1;
        foreach (var c in new[] { "ADMINISTRADOR", "ADMIN_ESCUELAS", "ORGANIZADOR_LIGAS", "ENTRENADOR", "TUTOR", "JUGADOR" }) db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        var org = new Organizacion { Id = Guid.NewGuid(), Nombre = "Escuela A", Tipo = OrganizacionTipo.Escuela };
        db.Organizaciones.Add(org); db.SaveChanges();
        return (db, new AuthService(db, new Pbkdf2PasswordHasher(), new FakeToken(), new FakeReset(), Tokens(), TimeProvider.System), org.Id);
    }

    private static void Invitar(LigariaIaDbContext db, Guid org, string email, string rol = "ENTRENADOR")
    {
        db.Invitaciones.Add(new Invitacion { Id = Guid.NewGuid(), OrganizacionId = org, Email = email, RolId = db.Roles.Single(r => r.Codigo == rol).Id, CreatedAt = DateTimeOffset.UtcNow, CaducaEn = DateTimeOffset.UtcNow.AddDays(30) });
        db.SaveChanges();
    }

    [Fact]
    public void El_token_depende_del_correo_y_de_la_clave_y_no_distingue_mayusculas_en_el_correo()
    {
        var t = Tokens();
        var tk = t.Crear("ana@x.es");
        Assert.Equal(tk, t.Crear(" ANA@x.es "));
        Assert.NotEqual(tk, t.Crear("beto@x.es"));
        Assert.NotEqual(tk, Tokens("otra-clave-distinta-de-al-menos-32-caracteres!").Crear("ana@x.es"));
        Assert.DoesNotContain('=', tk); Assert.DoesNotContain('+', tk); Assert.DoesNotContain('/', tk); // apto para una URL
        Assert.True(t.Valido("ana@x.es", tk));
        Assert.True(t.Valido("ANA@x.es", " " + tk + " "));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    [InlineData("token-inventado")]
    public void Un_token_ausente_o_falso_no_vale(string? token) => Assert.False(Tokens().Valido("ana@x.es", token));

    [Fact]
    public void El_token_de_otro_correo_no_vale()
    {
        var t = Tokens();
        Assert.False(t.Valido("beto@x.es", t.Crear("ana@x.es")));
    }

    [Fact]
    public async Task Registrarse_con_un_correo_invitado_sin_token_se_rechaza_y_la_invitacion_sigue_pendiente()
    {
        var (db, auth, org) = Mundo();
        Invitar(db, org, "ent@x.es");
        var e = await Assert.ThrowsAsync<AuthException>(() => auth.RegistrarAsync(new("ent@x.es", "Clave12345", "Eva", null, null, null), default));
        Assert.Equal("REGISTRO_SOLO_INVITACION", e.Codigo);
        Assert.Empty(db.Usuarios);
        Assert.Null(db.Invitaciones.Single().AplicadaEn);
    }

    [Fact]
    public async Task Con_un_token_falso_o_de_otro_correo_tambien_se_rechaza()
    {
        var (db, auth, org) = Mundo();
        Invitar(db, org, "ent@x.es");
        foreach (var falso in new[] { "inventado", Tokens().Crear("otro@x.es") })
            await Assert.ThrowsAsync<AuthException>(() => auth.RegistrarAsync(new("ent@x.es", "Clave12345", "Eva", null, null, null, null, falso), default));
        Assert.Empty(db.Usuarios);
    }

    [Fact]
    public async Task Con_el_token_del_correo_se_aplica_la_invitacion()
    {
        var (db, auth, org) = Mundo();
        Invitar(db, org, "ent@x.es");
        await auth.RegistrarAsync(new("ENT@x.es", "Clave12345", "Eva", null, null, null, "2026-12-14", Tokens().Crear("ent@x.es")), default);
        var u = db.Usuarios.Single();
        var a = db.AsignacionesRol.Include(x => x.Rol).Single(x => x.UsuarioId == u.Id);
        Assert.Equal(("ENTRENADOR", org), (a.Rol.Codigo, a.OrganizacionId));
        Assert.NotNull(db.Invitaciones.Single().AplicadaEn);
    }

    [Fact]
    public async Task Un_alta_de_escuela_con_un_correo_invitado_no_hereda_la_invitacion_sin_token()
    {
        var (db, auth, org) = Mundo();
        Invitar(db, org, "ent@x.es", "ADMIN_ESCUELAS");
        await auth.RegistrarAsync(new("ent@x.es", "Clave12345", "Eva", null, "escuela", "Mi escuela"), default);
        var u = db.Usuarios.Single();
        // Solo tiene el rol de su propia escuela nueva, no el de la invitación a «Escuela A».
        Assert.DoesNotContain(db.AsignacionesRol.Where(x => x.UsuarioId == u.Id), x => x.OrganizacionId == org);
        Assert.Null(db.Invitaciones.Single().AplicadaEn);
    }

    [Fact]
    public async Task La_invitacion_de_coorganizador_conserva_la_liga_al_registrarse()
    {
        var (db, auth, org) = Mundo();
        var comp = Guid.NewGuid();
        db.Invitaciones.Add(new Invitacion { Id = Guid.NewGuid(), OrganizacionId = org, Email = "co@x.es", RolId = db.Roles.Single(r => r.Codigo == "ORGANIZADOR_LIGAS").Id, CompeticionId = comp, CreatedAt = DateTimeOffset.UtcNow, CaducaEn = DateTimeOffset.UtcNow.AddDays(30) });
        db.SaveChanges();
        await auth.RegistrarAsync(new("co@x.es", "Clave12345", "Cris", null, null, null, null, Tokens().Crear("co@x.es")), default);
        Assert.Equal(comp, db.AsignacionesRol.Single().CompeticionId);
    }

    [Fact]
    public async Task Invitar_a_un_correo_sin_cuenta_envia_el_correo_y_con_cuenta_no()
    {
        var db = new LigariaIaDbContext(new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options);
        short id = 1;
        foreach (var c in new[] { "ADMINISTRADOR", "ADMIN_ESCUELAS", "ENTRENADOR" }) db.Roles.Add(new Rol { Id = id++, Codigo = c, Nombre = c });
        var org = new Organizacion { Id = Guid.NewGuid(), Nombre = "Escuela A", Tipo = OrganizacionTipo.Escuela };
        var admin = new Usuario { Id = Guid.NewGuid(), Email = "admin@a.es" };
        var yaTiene = new Usuario { Id = Guid.NewGuid(), Email = "ya@x.es" };
        db.Organizaciones.Add(org); db.Usuarios.AddRange(admin, yaTiene); db.SaveChanges();
        db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = admin.Id, RolId = 2, OrganizacionId = org.Id });
        db.SaveChanges();
        var avisos = new FakeInvitaciones();
        var svc = new EscuelaService(db, new Acceso(db), TimeProvider.System, avisos);

        await svc.InvitarAsync(admin.Id, org.Id, new("nuevo@x.es", "ENTRENADOR", null), default);
        await svc.InvitarAsync(admin.Id, org.Id, new("ya@x.es", "ENTRENADOR", null), default);

        var e = Assert.Single(avisos.Enviadas);
        Assert.Equal(("nuevo@x.es", "Escuela A", "entrenador/a"), e);
    }
}
