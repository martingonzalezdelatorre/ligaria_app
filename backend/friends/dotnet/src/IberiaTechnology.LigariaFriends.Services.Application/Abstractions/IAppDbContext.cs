using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.LigariaFriends.Services.Application.Abstractions;

/// <summary>Contrato de acceso a datos de Ligaria Friends.</summary>
public interface IAppDbContext
{
    DbSet<Usuario> Usuarios { get; }
    DbSet<Comercio> Comercios { get; }
    DbSet<Producto> Productos { get; }
    DbSet<Pista> Pistas { get; }
    DbSet<Reserva> Reservas { get; }
    DbSet<ReservaBloque> ReservaBloques { get; }
    DbSet<FranjaPista> FranjasPista { get; }
    DbSet<ExcepcionPista> ExcepcionesPista { get; }
    DbSet<TarifaClub> TarifasClub { get; }
    DbSet<Pedido> Pedidos { get; }
    DbSet<Notificacion> Notificaciones { get; }
    DbSet<NotificacionPreferencia> NotificacionesPreferencias { get; }
    DbSet<Grupo> Grupos { get; }
    DbSet<GrupoMiembro> GruposMiembros { get; }
    DbSet<Contacto> Contactos { get; }
    DbSet<Mensaje> Mensajes { get; }
    DbSet<Liga> Ligas { get; }
    DbSet<Participante> Participantes { get; }
    DbSet<ParticipanteJugador> ParticipantesJugadores { get; }
    DbSet<Partido> Partidos { get; }
    DbSet<SetPartido> SetsPartido { get; }
    DbSet<ResultadoPuntos> ResultadosPuntos { get; }
    DbSet<Amistoso> Amistosos { get; }
    DbSet<AmistosoJugador> AmistososJugadores { get; }
    DbSet<SetAmistoso> SetsAmistoso { get; }
    DbSet<ResultadoPuntosAmistoso> ResultadosPuntosAmistoso { get; }
    DbSet<ResultadoConfirmacion> Confirmaciones { get; }
    DbSet<BorradoAutorizacion> BorradoAutorizaciones { get; }
    DbSet<MarcadorVivo> Marcadores { get; }
    Task<int> SaveChangesAsync(CancellationToken ct = default);
}
