using IberiaTechnology.LigariaFriends.Services.Application.Auth;
using Microsoft.Extensions.DependencyInjection;

namespace IberiaTechnology.LigariaFriends.Services.Application;

public static class DependencyInjection
{
    public static IServiceCollection AddApplication(this IServiceCollection services)
    {
        services.AddSingleton(TimeProvider.System);
        services.AddScoped<AuthService>();
        return services;
    }
}
