using IberiaTechnology.Ligariaia.Services.Application.Auth;
using Microsoft.Extensions.DependencyInjection;

namespace IberiaTechnology.Ligariaia.Services.Application;

public static class DependencyInjection
{
    public static IServiceCollection AddApplication(this IServiceCollection services)
    {
        services.AddSingleton(TimeProvider.System);
        services.AddScoped<AuthService>();
        services.AddScoped<Escuela.Acceso>();
        services.AddScoped<Escuela.EscuelaService>();
        services.AddScoped<Ligas.LigasService>();
        services.AddScoped<Calendario.Clasificador>();
        services.AddScoped<Calendario.CalendarioService>();
        services.AddScoped<Calendario.EncuentrosService>();
        services.AddScoped<Entrenos.EntrenosService>();
        services.AddScoped<Familia.FamiliaService>();
        services.AddScoped<Derechos.DerechosService>();
        services.AddScoped<Derechos.CuentaService>();
        services.AddScoped<TextosLegales.TextosLegalesService>();
        services.AddScoped<Notificaciones.Notificador>();
        services.AddScoped<Notificaciones.NotificacionesService>();
        services.AddScoped<Admin.AdminOrganizacionesService>();
        services.AddScoped<Suscripciones.SuscripcionService>();
        services.AddScoped<Presentacion.PresentacionService>();
        return services;
    }
}
