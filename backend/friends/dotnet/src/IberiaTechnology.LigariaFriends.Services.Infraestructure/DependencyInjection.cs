using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;
using IberiaTechnology.LigariaFriends.Services.Infraestructure.Security;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure;

public static class DependencyInjection
{
    public static IServiceCollection AddInfraestructure(this IServiceCollection services, IConfiguration config)
    {
        var asm = typeof(DependencyInjection).Assembly.GetName().Name;
        services.AddDbContext<LigariaFriendsDbContext>(o =>
            o.UseSqlServer(config.GetConnectionString("LigariaFriends"), s => s.MigrationsAssembly(asm).EnableRetryOnFailure()));
        services.AddScoped<IAppDbContext>(sp => sp.GetRequiredService<LigariaFriendsDbContext>());

        services.AddOptions<JwtOptions>().Bind(config.GetSection(JwtOptions.Section))
            .Validate(o => o.Key.Length >= 32, "Jwt:Key debe tener al menos 32 caracteres (user-secrets o variable Jwt__Key).")
            .ValidateOnStart();
        services.AddSingleton<IberiaTechnology.LigariaFriends.Services.Application.Abstractions.IPasswordHasher, Pbkdf2PasswordHasher>();
        services.AddSingleton<ITokenService, JwtTokenService>();
        services.Configure<ResetOptions>(config.GetSection(ResetOptions.Section));
        services.AddScoped<IPasswordResetNotifier, SmtpPasswordResetNotifier>();
        services.AddScoped<IVerificacionCorreoNotifier, SmtpVerificacionCorreoNotifier>();
        services.AddScoped<IInvitacionGrupoNotifier, SmtpInvitacionGrupoNotifier>();
        services.AddScoped<INotificacionEmailSender, SmtpNotificacionEmailSender>();
        return services;
    }
}
