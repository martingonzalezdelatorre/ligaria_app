using Microsoft.EntityFrameworkCore;
namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;

/// <summary>Base de datos Ligaria_Friends (ligas entre amigos).</summary>
public class LigariaFriendsDbContext(DbContextOptions<LigariaFriendsDbContext> options) : AppDbContextBase(options);
