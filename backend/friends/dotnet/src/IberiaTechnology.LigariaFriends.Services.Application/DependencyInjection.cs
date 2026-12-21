using IberiaTechnology.LigariaFriends.Services.Application.Auth;
using IberiaTechnology.LigariaFriends.Services.Application.Grupos;
using IberiaTechnology.LigariaFriends.Services.Application.Perfil;
using IberiaTechnology.LigariaFriends.Services.Application.Social;
using Microsoft.Extensions.DependencyInjection;

namespace IberiaTechnology.LigariaFriends.Services.Application;

public static class DependencyInjection
{
    public static IServiceCollection AddApplication(this IServiceCollection services)
    {
        services.AddSingleton(TimeProvider.System);
        services.AddScoped<AuthService>();
        services.AddScoped<GruposService>();
        services.AddScoped<SocialService>();
        services.AddScoped<PerfilService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Ligas.LigasService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Amistosos.AmistososService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Amistosos.ConfirmacionesService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Amistosos.MarcadorService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Ranking.RankingService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Tienda.TiendaService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Clubes.ClubService>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Notificaciones.Notificador>();
        services.AddScoped<IberiaTechnology.LigariaFriends.Services.Application.Notificaciones.NotificacionesService>();
        return services;
    }
}
