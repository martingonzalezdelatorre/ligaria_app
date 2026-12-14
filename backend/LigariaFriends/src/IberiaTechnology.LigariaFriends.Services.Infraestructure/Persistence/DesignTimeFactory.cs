using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;

// Usada solo por "dotnet ef". La cadena de conexión real NO está en el repositorio:
// se pasa por la variable de entorno LIGARIA_FRIENDS_CONNECTION.
public class LigariaFriendsDbContextDesignFactory : IDesignTimeDbContextFactory<LigariaFriendsDbContext>
{
    public LigariaFriendsDbContext CreateDbContext(string[] args)
    {
        var cs = Environment.GetEnvironmentVariable("LIGARIA_FRIENDS_CONNECTION") ?? "Server=.;Database=Ligaria_Friends;Trusted_Connection=True;TrustServerCertificate=True";
        var o = new DbContextOptionsBuilder<LigariaFriendsDbContext>()
            .UseSqlServer(cs, s => s.MigrationsAssembly(typeof(LigariaFriendsDbContext).Assembly.GetName().Name)).Options;
        return new LigariaFriendsDbContext(o);
    }
}
