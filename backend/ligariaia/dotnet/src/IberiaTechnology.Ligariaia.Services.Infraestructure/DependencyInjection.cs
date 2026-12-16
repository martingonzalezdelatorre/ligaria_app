using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Security;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure;

public static class DependencyInjection
{
    public static IServiceCollection AddInfraestructure(this IServiceCollection services, IConfiguration config)
    {
        var asm = typeof(DependencyInjection).Assembly.GetName().Name;
        services.AddDbContext<LigariaIaDbContext>(o =>
            o.UseSqlServer(config.GetConnectionString("LigariaIA"), s => s.MigrationsAssembly(asm).EnableRetryOnFailure()));
        services.AddScoped<IAppDbContext>(sp => sp.GetRequiredService<LigariaIaDbContext>());

        services.AddOptions<JwtOptions>().Bind(config.GetSection(JwtOptions.Section))
            .Validate(o => o.Key.Length >= 32, "Jwt:Key debe tener al menos 32 caracteres (user-secrets o variable Jwt__Key).")
            .ValidateOnStart();
        services.AddSingleton<IberiaTechnology.Ligariaia.Services.Application.Abstractions.IPasswordHasher, Pbkdf2PasswordHasher>();
        services.AddSingleton<ITokenService, JwtTokenService>();
        services.Configure<ResetOptions>(config.GetSection(ResetOptions.Section));
        services.AddScoped<IPasswordResetNotifier, SmtpPasswordResetNotifier>();
        services.AddSingleton<IInvitacionTokens, HmacInvitacionTokens>();
        services.AddScoped<IInvitacionFamiliaNotifier, SmtpInvitacionFamiliaNotifier>();
        services.AddScoped<IInvitacionNotifier, SmtpInvitacionNotifier>();
        services.AddScoped<IBienvenidaNotifier, SmtpBienvenidaNotifier>();
        services.AddScoped<INotificacionEmailSender, SmtpNotificacionEmailSender>();
        return services;
    }
}
