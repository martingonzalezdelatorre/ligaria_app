using System.Text;
using IberiaTechnology.LigariaFriends.Services.Application;
using IberiaTechnology.LigariaFriends.Services.Infraestructure;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;
using IberiaTechnology.LigariaFriends.Services.API.Infrastructure;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;

var builder = WebApplication.CreateBuilder(args);

// En desarrollo, si no hay Jwt:Key, se genera una efímera (los tokens dejan de valer al reiniciar).
// Fuera de desarrollo la clave es obligatoria (variable Jwt__Key o gestor de secretos) y la API no arranca sin ella.
if (builder.Environment.IsDevelopment() && string.IsNullOrEmpty(builder.Configuration["Jwt:Key"]))
    builder.Configuration["Jwt:Key"] = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(48));
builder.Services.AddControllers();
// Origen(es) de la app web (Cors:Origins, separados por comas); en desarrollo se admite cualquiera.
var origenes = (builder.Configuration["Cors:Origins"] ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
builder.Services.AddCors(o => o.AddDefaultPolicy(p =>
{
    if (origenes.Length > 0) p.WithOrigins(origenes).AllowAnyHeader().AllowAnyMethod();
    else if (builder.Environment.IsDevelopment()) p.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod();
}));
builder.Services.AddOpenApi();
builder.Services.AddApplication();
builder.Services.AddInfraestructure(builder.Configuration);
builder.Services.AddExceptionHandler<AuthExceptionHandler>();
builder.Services.AddProblemDetails();
builder.Services.AddHostedService<IberiaTechnology.LigariaFriends.Services.API.EnvioEmailsWorker>();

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

app.UseExceptionHandler();
if (app.Environment.IsDevelopment()) app.MapOpenApi();
app.UseHttpsRedirection();
app.UseCors();
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();
app.Run();
