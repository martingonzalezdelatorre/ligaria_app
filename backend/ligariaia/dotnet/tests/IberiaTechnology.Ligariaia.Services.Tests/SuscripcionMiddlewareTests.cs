using System.Security.Claims;
using System.Text.Json;
using Xunit;
using IberiaTechnology.Ligariaia.Services.API.Infrastructure;
using IberiaTechnology.Ligariaia.Services.Application.Escuela;
using IberiaTechnology.Ligariaia.Services.Application.Suscripciones;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Tests;

/// <summary>El middleware aplica la regla de solo lectura sobre peticiones HTTP reales (método, ruta y usuario).</summary>
public class SuscripcionMiddlewareTests
{
    private sealed class Reloj(DateTimeOffset ahora) : TimeProvider { public override DateTimeOffset GetUtcNow() => ahora; }
    private static readonly DateTimeOffset Hoy = new(2026, 12, 21, 10, 0, 0, TimeSpan.Zero);

    private sealed class Mundo
    {
        public SuscripcionService Svc = null!;
        public Guid Ana, OrgA;
    }

    /// <summary>Ana es admin de una escuela cuya prueba terminó hace 2 días.</summary>
    private static Mundo Crear(PlanTipo plan = PlanTipo.Prueba, int diasDePrueba = -2)
    {
        var db = new LigariaIaDbContext(new DbContextOptionsBuilder<LigariaIaDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options);
        db.Roles.Add(new Rol { Id = 1, Codigo = "ADMIN_ESCUELAS", Nombre = "x" });
        var org = new Organizacion { Id = Guid.NewGuid(), Nombre = "A", Tipo = OrganizacionTipo.Escuela, Plan = plan, PruebaHasta = Hoy.AddDays(diasDePrueba) };
        var ana = new Usuario { Id = Guid.NewGuid(), Email = "ana@x.es" };
        db.Organizaciones.Add(org); db.Usuarios.Add(ana); db.SaveChanges();
        db.AsignacionesRol.Add(new AsignacionRol { Id = Guid.NewGuid(), UsuarioId = ana.Id, RolId = 1, OrganizacionId = org.Id }); db.SaveChanges();
        return new Mundo { Svc = new SuscripcionService(db, new Acceso(db), new Reloj(Hoy)), Ana = ana.Id, OrgA = org.Id };
    }

    private static async Task<(int Status, bool LlegoAlSiguiente, string Tipo)> Enviar(Mundo m, string metodo, string ruta, bool autenticado = true)
    {
        var ctx = new DefaultHttpContext();
        ctx.Request.Method = metodo;
        ctx.Request.Path = ruta;
        ctx.Response.Body = new MemoryStream();
        if (autenticado) ctx.User = new ClaimsPrincipal(new ClaimsIdentity([new Claim("sub", m.Ana.ToString())], "Bearer"));
        var llego = false;
        await new SuscripcionMiddleware(_ => { llego = true; return Task.CompletedTask; }).InvokeAsync(ctx, m.Svc);
        ctx.Response.Body.Position = 0;
        var tipo = ctx.Response.Body.Length == 0 ? "" : JsonDocument.Parse(ctx.Response.Body).RootElement.GetProperty("type").GetString() ?? "";
        return (ctx.Response.StatusCode, llego, tipo);
    }

    [Fact]
    public async Task Con_la_suscripcion_caducada_una_escritura_recibe_402_y_no_llega_al_controlador()
    {
        var m = Crear();
        var (status, llego, tipo) = await Enviar(m, "POST", $"/api/organizaciones/{m.OrgA}/equipos");
        Assert.Equal((402, false, "SUSCRIPCION_CADUCADA"), (status, llego, tipo));
        var otra = await Enviar(m, "DELETE", "/api/equipos/abc");                       // ruta sin organización: todas las suyas están caducadas
        Assert.Equal((402, false), (otra.Status, otra.LlegoAlSiguiente));
    }

    [Theory]
    [InlineData("GET", "/api/equipos")]
    [InlineData("HEAD", "/api/equipos")]
    [InlineData("POST", "/api/auth/cambiar-password")]
    [InlineData("DELETE", "/api/mi-cuenta")]
    [InlineData("PUT", "/api/notificaciones/leidas")]
    [InlineData("PUT", "/api/jugadores/11111111-1111-1111-1111-111111111111/consentimiento")]
    [InlineData("GET", "/api/suscripcion/mia")]
    public async Task La_consulta_y_los_derechos_de_las_personas_siguen_funcionando(string metodo, string ruta)
    {
        var m = Crear();
        var (status, llego, _) = await Enviar(m, metodo, ruta);
        Assert.Equal((200, true), (status, llego));
    }

    [Fact]
    public async Task Con_la_suscripcion_en_vigor_o_exenta_todo_pasa()
    {
        Assert.True((await Enviar(Crear(diasDePrueba: 5), "POST", "/api/equipos")).LlegoAlSiguiente);
        Assert.True((await Enviar(Crear(PlanTipo.Exento), "POST", "/api/equipos")).LlegoAlSiguiente);
    }

    [Fact]
    public async Task Las_peticiones_anonimas_no_se_tocan()
    {
        var (status, llego, _) = await Enviar(Crear(), "POST", "/api/auth/login", autenticado: false);
        Assert.Equal((200, true), (status, llego));
        Assert.True((await Enviar(Crear(), "POST", "/api/publico/solicitudes-presentacion", autenticado: false)).LlegoAlSiguiente);
    }
}
