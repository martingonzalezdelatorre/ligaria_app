using System.Text;
using IberiaTechnology.Ligariaia.Services.Application;
using IberiaTechnology.Ligariaia.Services.Infraestructure;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Security;
using IberiaTechnology.Ligariaia.Services.API.Infrastructure;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;

var builder = WebApplication.CreateBuilder(args);

// En desarrollo, si no hay Jwt:Key, se genera una efímera (los tokens dejan de valer al reiniciar).
// Fuera de desarrollo la clave es obligatoria (variable Jwt__Key o gestor de secretos) y la API no arranca sin ella.
if (builder.Environment.IsDevelopment() && string.IsNullOrEmpty(builder.Configuration["Jwt:Key"]))
    builder.Configuration["Jwt:Key"] = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(48));
builder.Services.AddControllers();
builder.Services.AddHostedService<IberiaTechnology.Ligariaia.Services.API.EnvioEmailsWorker>();
// Origen(es) de la app web (Cors:Origins, separados por comas); en desarrollo se admite cualquiera.
var origenes = (builder.Configuration["Cors:Origins"] ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
builder.Services.AddCors(o => o.AddDefaultPolicy(p =>
{
    if (origenes.Length > 0) p.WithOrigins(origenes).AllowAnyHeader().AllowAnyMethod();
    else if (builder.Environment.IsDevelopment()) p.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod();
}));
// Límite por IP en los formularios públicos (alta, recuperación y solicitudes): frena el abuso automatizado.
builder.Services.AddRateLimiter(o =>
{
    o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    o.AddPolicy("publico", ctx => System.Threading.RateLimiting.RateLimitPartition.GetFixedWindowLimiter(
        ctx.Connection.RemoteIpAddress?.ToString() ?? "desconocida",
        _ => new System.Threading.RateLimiting.FixedWindowRateLimiterOptions { PermitLimit = 30, Window = TimeSpan.FromMinutes(1) }));
});
builder.Services.AddOpenApi();
builder.Services.AddApplication();
builder.Services.AddInfraestructure(builder.Configuration);
builder.Services.AddExceptionHandler<AuthExceptionHandler>();
builder.Services.AddProblemDetails();

var jwt = builder.Configuration.GetSection(JwtOptions.Section).Get<JwtOptions>() ?? new JwtOptions();
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o =>
    {
        o.MapInboundClaims = false;
        o.TokenValidationParameters = new TokenValidationParameters
        {
            ValidIssuer = jwt.Issuer, ValidAudience = jwt.Audience,
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwt.Key)),
            NameClaimType = "name", RoleClaimType = System.Security.Claims.ClaimTypes.Role,
            ClockSkew = TimeSpan.FromMinutes(1),
        };
    });
builder.Services.AddAuthorization();

var app = builder.Build();
// Uso: dotnet run -- crear-admin correo@dominio.es "Nombre"   (la contraseña va en la variable LIGARIA_ADMIN_PASSWORD)
if (args.Length >= 2 && args[0] == "crear-admin")
{
    var pwd = Environment.GetEnvironmentVariable("LIGARIA_ADMIN_PASSWORD") ?? throw new InvalidOperationException("Falta LIGARIA_ADMIN_PASSWORD.");
    await using var scope = app.Services.CreateAsyncScope();
    var creado = await scope.ServiceProvider.GetRequiredService<IberiaTechnology.Ligariaia.Services.Application.Auth.AuthService>()
        .CrearAdministradorAsync(args[1], pwd, args.Length > 2 ? args[2] : null, CancellationToken.None);
    Console.WriteLine(creado ? "Administrador creado: " + args[1] : "Administrador actualizado: " + args[1]);
    return;
}

app.UseExceptionHandler();
if (app.Environment.IsDevelopment()) app.MapOpenApi();
app.UseHttpsRedirection();
app.UseCors();
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
app.UseMiddleware<IberiaTechnology.Ligariaia.Services.API.Infrastructure.SuscripcionMiddleware>();
app.MapControllers();
app.Run();
