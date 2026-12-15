using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;

// Usada solo por "dotnet ef". La cadena de conexión real NO está en el repositorio:
// se pasa por la variable de entorno LIGARIA_IA_CONNECTION.
public class LigariaIaDbContextDesignFactory : IDesignTimeDbContextFactory<LigariaIaDbContext>
{
    public LigariaIaDbContext CreateDbContext(string[] args)
    {
        var cs = Environment.GetEnvironmentVariable("LIGARIA_IA_CONNECTION") ?? "Server=.;Database=LigariaIA;Trusted_Connection=True;TrustServerCertificate=True";
        var o = new DbContextOptionsBuilder<LigariaIaDbContext>()
            .UseSqlServer(cs, s => s.MigrationsAssembly(typeof(LigariaIaDbContext).Assembly.GetName().Name)).Options;
        return new LigariaIaDbContext(o);
    }
}
