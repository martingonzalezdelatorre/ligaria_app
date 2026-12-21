using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace IberiaTechnology.Ligariaia.Services.Application.Abstractions;

/// <summary>Contrato de acceso a datos compartido por LigariaIA y Ligaria Friends.</summary>
public interface IAppDbContext
{
    DbSet<Usuario> Usuarios { get; }
    DbSet<Rol> Roles { get; }
    DbSet<Permiso> Permisos { get; }
    DbSet<RolPermiso> RolesPermisos { get; }
    DbSet<AsignacionRol> AsignacionesRol { get; }
    DbSet<Invitacion> Invitaciones { get; }
    DbSet<Organizacion> Organizaciones { get; }
    DbSet<PagoSuscripcion> PagosSuscripcion { get; }
    DbSet<Sede> Sedes { get; }
    DbSet<Pista> Pistas { get; }
    DbSet<Jugador> Jugadores { get; }
    DbSet<TutorJugador> TutoresJugador { get; }
    DbSet<Equipo> Equipos { get; }
    DbSet<EquipoMiembro> EquiposMiembros { get; }
    DbSet<EntrenadorEquipo> EntrenadoresEquipo { get; }
    DbSet<Entreno> Entrenos { get; }
    DbSet<Convocatoria> Convocatorias { get; }
    DbSet<ConsentimientoTutor> Consentimientos { get; }
    DbSet<TextoLegal> TextosLegales { get; }
    DbSet<TextoLegalVersion> TextosLegalesVersiones { get; }
    DbSet<AceptacionTextoLegal> AceptacionesTextoLegal { get; }
    DbSet<Notificacion> Notificaciones { get; }
    DbSet<SolicitudPresentacion> SolicitudesPresentacion { get; }
    DbSet<NotificacionPreferencia> NotificacionesPreferencias { get; }
    DbSet<Competicion> Competiciones { get; }
    DbSet<CompeticionOrg> CompeticionesOrg { get; }
    DbSet<Categoria> Categorias { get; }
    DbSet<Inscripcion> Inscripciones { get; }
    DbSet<Jornada> Jornadas { get; }
    DbSet<Encuentro> Encuentros { get; }
    DbSet<Partido> Partidos { get; }
    DbSet<PartidoJugador> PartidosJugadores { get; }
    DbSet<SetPartido> SetsPartido { get; }
    DbSet<Clasificacion> Clasificaciones { get; }
    Task<int> SaveChangesAsync(CancellationToken ct = default);
}
