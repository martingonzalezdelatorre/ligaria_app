using Microsoft.EntityFrameworkCore;
namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;

/// <summary>Base de datos LigariaIA (ligas de escuelas y ayuntamientos).</summary>
public class LigariaIaDbContext(DbContextOptions<LigariaIaDbContext> options) : AppDbContextBase(options);
