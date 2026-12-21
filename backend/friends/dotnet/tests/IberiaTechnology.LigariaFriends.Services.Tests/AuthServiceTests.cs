using Xunit;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Application.Auth;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace IberiaTechnology.LigariaFriends.Services.Tests;

public class AuthServiceTests
{
    private sealed class FakeNotifier : IPasswordResetNotifier
    {
        public List<(string Email, string Token)> Enviados { get; } = [];
        public Task EnviarAsync(Usuario u, string token, CancellationToken ct) { Enviados.Add((u.Email, token)); return Task.CompletedTask; }
    }

    private sealed class FakeVerificacion : IVerificacionCorreoNotifier
    {
        public List<(string Email, string Token)> Enviados { get; } = [];
        public bool Falla { get; set; }
        public Task EnviarAsync(Usuario u, string token, CancellationToken ct)
        {
            if (Falla) throw new InvalidOperationException("SMTP caído");
            Enviados.Add((u.Email, token)); return Task.CompletedTask;
        }
    }

    private FakeVerificacion _verif = new();

    /// <summary>Registra y confirma el correo con el enlace enviado.</summary>
    private async Task Alta(AuthService svc, RegistroRequest req)
    {
        await svc.RegistrarAsync(req, default);
        var (mail, token) = _verif.Enviados[^1];
        await svc.VerificarCorreoAsync(mail, token, default);
    }

    private (LigariaFriendsDbContext Db, AuthService Svc, FakeNotifier Notif, ITokenService Tokens) Crear()
    {
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        var db = new LigariaFriendsDbContext(o);
        var notif = new FakeNotifier();
        var tokens = new JwtTokenService(Options.Create(new JwtOptions { Key = new string('k', 48) }), TimeProvider.System);
        return (db, new AuthService(db, new Pbkdf2PasswordHasher(), tokens, notif, _verif, TimeProvider.System), notif, tokens);
    }

    private static RegistroRequest Reg(string mail = "ana@x.es", string pass = "Clave1234", string? tienda = null) => new(mail, pass, "Ana", "López", tienda);

    [Fact]
    public async Task Registro_de_jugador_crea_la_cuenta_sin_verificar_y_envia_el_enlace()
    {
        var (db, svc, _, _) = Crear();
        await svc.RegistrarAsync(Reg("  ANA@X.es "), default);
        var u = await db.Usuarios.SingleAsync();
        Assert.False(u.EmailVerificado);
        var (mail, token) = Assert.Single(_verif.Enviados);
        Assert.Equal("ana@x.es", mail);
        Assert.NotEqual(token, u.VerificacionTokenHash); // en base solo se guarda el hash
        Assert.Equal(("ana@x.es", CuentaTipo.Jugador, "Ana", "López"), (u.Email, u.TipoCuenta, u.Nombre, u.Apellidos));
        Assert.True(u.Buscable); Assert.True(u.Notificaciones); Assert.False(u.RankingGlobal); Assert.False(u.TelefonoVisible);
        Assert.NotEqual("Clave1234", u.PasswordHash);
        Assert.Empty(await db.Comercios.ToListAsync());
    }

    [Fact]
    public async Task Registro_de_tienda_crea_el_comercio_y_la_cuenta_es_de_tipo_tienda()
    {
        var (db, svc, _, _) = Crear();
        await svc.RegistrarAsync(new("tienda@x.es", "Clave1234", null, null, " Padel Sur "), default);
        var u = await db.Usuarios.SingleAsync();
        Assert.Equal(CuentaTipo.Tienda, u.TipoCuenta); Assert.Equal("Padel Sur", u.Nombre); // sin nombre propio, usa el de la tienda
        var c = await db.Comercios.SingleAsync();
        Assert.Equal(("Padel Sur", ComercioTipo.Tienda, u.Id), (c.Nombre, c.Tipo, c.OwnerId));
        var p = await svc.PerfilAsync(u.Id, default);
        Assert.Equal("TIENDA", p.TipoCuenta);
        var vacia = await Assert.ThrowsAsync<AuthException>(() => svc.RegistrarAsync(new("t2@x.es", "Clave1234", "X", null, "   "), default));
        Assert.Equal("TIENDA_REQUERIDA", vacia.Codigo);
        Assert.Empty(await db.Usuarios.Where(x => x.Email == "t2@x.es").ToListAsync()); // no queda cuenta a medias
    }

    [Theory]
    [InlineData("no-es-correo", "Clave1234", "EMAIL_INVALIDO")]
    [InlineData("a@x.es", "corta1", "PASSWORD_DEBIL")]
    [InlineData("a@x.es", "sinnumeros", "PASSWORD_DEBIL")]
    [InlineData("a@x.es", "12345678", "PASSWORD_DEBIL")]
    public async Task Registro_valida_correo_y_contrasena(string mail, string pass, string codigo)
    {
        var (_, svc, _, _) = Crear();
        Assert.Equal(codigo, (await Assert.ThrowsAsync<AuthException>(() => svc.RegistrarAsync(Reg(mail, pass), default))).Codigo);
    }

    [Fact]
    public async Task No_se_puede_registrar_dos_veces_el_mismo_correo()
    {
        var (_, svc, _, _) = Crear();
        await svc.RegistrarAsync(Reg(), default);
        var e = await Assert.ThrowsAsync<AuthException>(() => svc.RegistrarAsync(Reg("ANA@x.es"), default));
        Assert.Equal((409, "EMAIL_EXISTE"), (e.Status, e.Codigo));
    }

    [Fact]
    public async Task Login_correcto_incorrecto_y_bloqueo_tras_cinco_fallos()
    {
        var (db, svc, _, _) = Crear();
        await Alta(svc, Reg());
        Assert.False(string.IsNullOrEmpty((await svc.LoginAsync(new("ana@x.es", "Clave1234"), default)).AccessToken));
        Assert.Equal(401, (await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("nadie@x.es", "Clave1234"), default))).Status);
        for (var i = 0; i < 5; i++) Assert.Equal("CREDENCIALES_INVALIDAS", (await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "mal"), default))).Codigo);
        Assert.NotNull((await db.Usuarios.SingleAsync()).BloqueadoHasta);
        Assert.Equal(423, (await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "Clave1234"), default))).Status);
    }

    [Fact]
    public async Task Una_cuenta_desactivada_no_entra()
    {
        var (db, svc, _, _) = Crear();
        await Alta(svc, Reg());
        (await db.Usuarios.SingleAsync()).Activo = false; await db.SaveChangesAsync();
        await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "Clave1234"), default));
    }

    [Fact]
    public async Task Cambiar_contrasena_exige_la_actual_y_una_nueva_valida()
    {
        var (db, svc, _, _) = Crear();
        await Alta(svc, Reg());
        var id = (await db.Usuarios.SingleAsync()).Id;
        Assert.Equal("PASSWORD_ACTUAL_INCORRECTA", (await Assert.ThrowsAsync<AuthException>(() => svc.CambiarPasswordAsync(id, new("mal", "Nueva12345"), default))).Codigo);
        Assert.Equal("PASSWORD_DEBIL", (await Assert.ThrowsAsync<AuthException>(() => svc.CambiarPasswordAsync(id, new("Clave1234", "corta"), default))).Codigo);
        await svc.CambiarPasswordAsync(id, new("Clave1234", "Nueva12345"), default);
        await svc.LoginAsync(new("ana@x.es", "Nueva12345"), default);
        await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "Clave1234"), default));
    }

    [Fact]
    public async Task Recuperar_contrasena_envia_un_token_de_un_solo_uso_y_no_revela_si_el_correo_existe()
    {
        var (db, svc, notif, _) = Crear();
        await svc.RegistrarAsync(Reg(), default);
        await svc.SolicitarResetAsync(new("desconocido@x.es"), default);
        Assert.Empty(notif.Enviados);
        await svc.SolicitarResetAsync(new("ANA@x.es"), default);
        var (mail, token) = Assert.Single(notif.Enviados);
        Assert.Equal("ana@x.es", mail);
        Assert.NotEqual(token, (await db.Usuarios.SingleAsync()).ResetTokenHash); // en base solo se guarda el hash
        Assert.Equal("TOKEN_INVALIDO", (await Assert.ThrowsAsync<AuthException>(() => svc.RestablecerPasswordAsync(new("ana@x.es", "otro", "Nueva12345"), default))).Codigo);
        await svc.RestablecerPasswordAsync(new("ana@x.es", token, "Nueva12345"), default);
        await svc.LoginAsync(new("ana@x.es", "Nueva12345"), default);
        await Assert.ThrowsAsync<AuthException>(() => svc.RestablecerPasswordAsync(new("ana@x.es", token, "Otra123456"), default)); // ya usado
    }

    [Fact]
    public async Task El_token_lleva_el_tipo_de_cuenta_como_rol()
    {
        var (db, svc, _, _) = Crear();
        await Alta(svc, Reg(tienda: "Mi tienda"));
        var t = await svc.LoginAsync(new("ana@x.es", "Clave1234"), default);
        var jwt = new System.IdentityModel.Tokens.Jwt.JwtSecurityTokenHandler().ReadJwtToken(t.AccessToken);
        Assert.Contains(jwt.Claims, c => (c.Type == "role" || c.Type == System.Security.Claims.ClaimTypes.Role) && c.Value == "TIENDA");
        Assert.Equal((await db.Usuarios.SingleAsync()).Id.ToString(), jwt.Subject);
    }

    [Fact]
    public async Task Sin_confirmar_el_correo_no_se_entra_y_el_enlace_solo_vale_si_es_el_suyo()
    {
        var (db, svc, _, _) = Crear();
        await svc.RegistrarAsync(Reg(), default);
        var e = await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "Clave1234"), default));
        Assert.Equal((403, "CORREO_NO_VERIFICADO"), (e.Status, e.Codigo));
        Assert.Single(_verif.Enviados); // recién enviado: no se repite
        Assert.Equal("CREDENCIALES_INVALIDAS", (await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "mal"), default))).Codigo);
        Assert.Equal("TOKEN_INVALIDO", (await Assert.ThrowsAsync<AuthException>(() => svc.VerificarCorreoAsync("ana@x.es", "otro", default))).Codigo);

        var token = _verif.Enviados[0].Token;
        await svc.VerificarCorreoAsync("ANA@x.es", token, default);
        await svc.VerificarCorreoAsync("ana@x.es", token, default); // pulsar dos veces no falla
        await svc.LoginAsync(new("ana@x.es", "Clave1234"), default);
    }

    [Fact]
    public async Task Un_enlace_caducado_no_confirma_y_al_entrar_se_envia_otro()
    {
        var (db, svc, _, _) = Crear();
        await svc.RegistrarAsync(Reg(), default);
        (await db.Usuarios.SingleAsync()).VerificacionExpiraEn = DateTimeOffset.UtcNow.AddMinutes(-1); await db.SaveChangesAsync();
        await Assert.ThrowsAsync<AuthException>(() => svc.VerificarCorreoAsync("ana@x.es", _verif.Enviados[0].Token, default));
        await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "Clave1234"), default));
        Assert.Equal(2, _verif.Enviados.Count);
        await svc.VerificarCorreoAsync("ana@x.es", _verif.Enviados[1].Token, default);
    }

    [Fact]
    public async Task Si_el_correo_no_sale_se_avisa_y_se_reenvia_al_entrar()
    {
        var (db, svc, _, _) = Crear();
        _verif.Falla = true;
        var e = await Assert.ThrowsAsync<AuthException>(() => svc.RegistrarAsync(Reg(), default));
        Assert.Equal("CORREO_NO_ENVIADO", e.Codigo);
        Assert.Single(await db.Usuarios.ToListAsync());
        _verif.Falla = false;
        await Assert.ThrowsAsync<AuthException>(() => svc.LoginAsync(new("ana@x.es", "Clave1234"), default));
        Assert.Single(_verif.Enviados);
    }
}
