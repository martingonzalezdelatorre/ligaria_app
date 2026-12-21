using System.Text.RegularExpressions;
using IberiaTechnology.Ligariaia.Services.Application.Abstractions;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Persistence;

/// <summary>
/// Modelo común (code first). LigariaIA y Ligaria Friends comparten el mismo modelo de datos
/// pero viven en bases de datos distintas, cada una con su historial de migraciones.
/// </summary>
public abstract class AppDbContextBase : DbContext, IAppDbContext
{
    protected AppDbContextBase(DbContextOptions options) : base(options) { }

    public DbSet<Usuario> Usuarios => Set<Usuario>();
    public DbSet<Rol> Roles => Set<Rol>();
    public DbSet<Permiso> Permisos => Set<Permiso>();
    public DbSet<RolPermiso> RolesPermisos => Set<RolPermiso>();
    public DbSet<AsignacionRol> AsignacionesRol => Set<AsignacionRol>();
    public DbSet<Invitacion> Invitaciones => Set<Invitacion>();
    public DbSet<Organizacion> Organizaciones => Set<Organizacion>();
    public DbSet<Sede> Sedes => Set<Sede>();
    public DbSet<Pista> Pistas => Set<Pista>();
    public DbSet<Jugador> Jugadores => Set<Jugador>();
    public DbSet<TutorJugador> TutoresJugador => Set<TutorJugador>();
    public DbSet<Equipo> Equipos => Set<Equipo>();
    public DbSet<EquipoMiembro> EquiposMiembros => Set<EquipoMiembro>();
    public DbSet<EntrenadorEquipo> EntrenadoresEquipo => Set<EntrenadorEquipo>();
    public DbSet<Entreno> Entrenos => Set<Entreno>();
    public DbSet<Convocatoria> Convocatorias => Set<Convocatoria>();
    public DbSet<ConsentimientoTutor> Consentimientos => Set<ConsentimientoTutor>();
    public DbSet<TextoLegal> TextosLegales => Set<TextoLegal>();
    public DbSet<TextoLegalVersion> TextosLegalesVersiones => Set<TextoLegalVersion>();
    public DbSet<AceptacionTextoLegal> AceptacionesTextoLegal => Set<AceptacionTextoLegal>();
    public DbSet<Notificacion> Notificaciones => Set<Notificacion>();
    public DbSet<PagoSuscripcion> PagosSuscripcion => Set<PagoSuscripcion>();
    public DbSet<SolicitudPresentacion> SolicitudesPresentacion => Set<SolicitudPresentacion>();
    public DbSet<NotificacionPreferencia> NotificacionesPreferencias => Set<NotificacionPreferencia>();
    public DbSet<Competicion> Competiciones => Set<Competicion>();
    public DbSet<CompeticionOrg> CompeticionesOrg => Set<CompeticionOrg>();
    public DbSet<Categoria> Categorias => Set<Categoria>();
    public DbSet<Inscripcion> Inscripciones => Set<Inscripcion>();
    public DbSet<Jornada> Jornadas => Set<Jornada>();
    public DbSet<Encuentro> Encuentros => Set<Encuentro>();
    public DbSet<Partido> Partidos => Set<Partido>();
    public DbSet<PartidoJugador> PartidosJugadores => Set<PartidoJugador>();
    public DbSet<SetPartido> SetsPartido => Set<SetPartido>();
    public DbSet<Clasificacion> Clasificaciones => Set<Clasificacion>();

    protected override void ConfigureConventions(ModelConfigurationBuilder cb)
    {
        // Los enums se guardan como texto en MAYÚSCULAS_CON_GUION_BAJO (mismos valores que en Supabase).
        cb.Properties<PlanTipo>().HaveConversion<UpperSnakeEnumConverter<PlanTipo>>().HaveMaxLength(20);
        cb.Properties<OrganizacionTipo>().HaveConversion<UpperSnakeEnumConverter<OrganizacionTipo>>().HaveMaxLength(30);
        cb.Properties<DeporteTipo>().HaveConversion<UpperSnakeEnumConverter<DeporteTipo>>().HaveMaxLength(30);
        cb.Properties<EquipoTipo>().HaveConversion<UpperSnakeEnumConverter<EquipoTipo>>().HaveMaxLength(30);
        cb.Properties<CompeticionTipo>().HaveConversion<UpperSnakeEnumConverter<CompeticionTipo>>().HaveMaxLength(30);
        cb.Properties<CompeticionFormato>().HaveConversion<UpperSnakeEnumConverter<CompeticionFormato>>().HaveMaxLength(30);
        cb.Properties<CompeticionEstado>().HaveConversion<UpperSnakeEnumConverter<CompeticionEstado>>().HaveMaxLength(30);
        cb.Properties<InscripcionEstado>().HaveConversion<UpperSnakeEnumConverter<InscripcionEstado>>().HaveMaxLength(30);
        cb.Properties<JornadaFase>().HaveConversion<UpperSnakeEnumConverter<JornadaFase>>().HaveMaxLength(30);
        cb.Properties<CompeticionVisibilidad>().HaveConversion<UpperSnakeEnumConverter<CompeticionVisibilidad>>().HaveMaxLength(30);
        cb.Properties<InvitacionEstado>().HaveConversion<UpperSnakeEnumConverter<InvitacionEstado>>().HaveMaxLength(30);
        cb.Properties<EncuentroEstado>().HaveConversion<UpperSnakeEnumConverter<EncuentroEstado>>().HaveMaxLength(30);
        cb.Properties<PartidoTipo>().HaveConversion<UpperSnakeEnumConverter<PartidoTipo>>().HaveMaxLength(30);
        cb.Properties<LadoTipo>().HaveConversion<UpperSnakeEnumConverter<LadoTipo>>().HaveMaxLength(30);
        cb.Properties<GeneroTipo>().HaveConversion<UpperSnakeEnumConverter<GeneroTipo>>().HaveMaxLength(30);
        cb.Properties<ManoTipo>().HaveConversion<UpperSnakeEnumConverter<ManoTipo>>().HaveMaxLength(30);
        cb.Properties<string>().HaveMaxLength(300);
    }

    protected override void OnModelCreating(ModelBuilder mb)
    {
        const string now = "SYSDATETIMEOFFSET()";
        const string newId = "NEWSEQUENTIALID()";

        mb.Entity<Usuario>(e =>
        {
            e.ToTable("usuario");
            e.HasIndex(x => x.Email).IsUnique();
            e.Property(x => x.Email).IsRequired();
            e.Property(x => x.Telefono).HasMaxLength(40);
            e.Property(x => x.PasswordHash).HasMaxLength(500);
            e.Property(x => x.ResetTokenHash).HasMaxLength(64);
            e.Property(x => x.TerminosVersion).HasMaxLength(20);
            e.Property(x => x.IntentosFallidos).HasDefaultValue(0);
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
        });

        mb.Entity<Rol>(e =>
        {
            e.ToTable("rol");
            e.HasIndex(x => x.Codigo).IsUnique();
            e.Property(x => x.Codigo).HasMaxLength(50);
            e.HasData(
                new Rol { Id = 1, Codigo = "ADMINISTRADOR", Nombre = "Administrador" },
                new Rol { Id = 2, Codigo = "ADMIN_ESCUELAS", Nombre = "Administrador de escuelas" },
                new Rol { Id = 3, Codigo = "ENTRENADOR", Nombre = "Entrenador" },
                new Rol { Id = 4, Codigo = "TUTOR", Nombre = "Padre/Madre o tutor" },
                new Rol { Id = 5, Codigo = "JUGADOR", Nombre = "Jugador" },
                new Rol { Id = 6, Codigo = "ORGANIZADOR_LIGAS", Nombre = "Organizador de ligas" });
        });

        mb.Entity<Permiso>(e =>
        {
            e.ToTable("permiso");
            e.HasIndex(x => x.Codigo).IsUnique();
            e.Property(x => x.Codigo).HasMaxLength(100);
        });

        mb.Entity<RolPermiso>(e =>
        {
            e.ToTable("rol_permiso");
            e.HasKey(x => new { x.RolId, x.PermisoId });
            e.HasOne(x => x.Rol).WithMany(r => r.Permisos).HasForeignKey(x => x.RolId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Permiso).WithMany().HasForeignKey(x => x.PermisoId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Organizacion>(e =>
        {
            e.ToTable("organizacion");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.Cif).HasMaxLength(30);
            e.Property(x => x.Direccion).HasMaxLength(200);
            e.Property(x => x.CodigoPostal).HasMaxLength(12);
            e.Property(x => x.Provincia).HasMaxLength(120);
            e.Property(x => x.Telefono).HasMaxLength(40);
            e.Property(x => x.EmailContacto).HasMaxLength(254);
            e.Property(x => x.Web).HasMaxLength(200);
            e.Property(x => x.Plan).HasDefaultValue(PlanTipo.Exento);
            e.Property(x => x.NotaFacturacion).HasMaxLength(500);
        });

        mb.Entity<PagoSuscripcion>(e =>
        {
            e.ToTable("pago_suscripcion");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Importe).HasPrecision(10, 2);
            e.Property(x => x.Referencia).HasMaxLength(120);
            e.HasOne(x => x.Organizacion).WithMany().HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Cascade);
            e.HasIndex(x => new { x.OrganizacionId, x.Fecha });
        });

        mb.Entity<Sede>(e =>
        {
            e.ToTable("sede");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.HasOne(x => x.Organizacion).WithMany(o => o.Sedes).HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Pista>(e =>
        {
            e.ToTable("pista");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.HasOne(x => x.Sede).WithMany(s => s.Pistas).HasForeignKey(x => x.SedeId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Jugador>(e =>
        {
            e.ToTable("jugador");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.UsuarioId).IsUnique().HasFilter("[usuario_id] IS NOT NULL");
            // SQL Server no admite varias rutas de cascada/SET NULL: la aplicación anula estas referencias al borrar.
            e.HasOne(x => x.Usuario).WithOne(u => u.Jugador).HasForeignKey<Jugador>(x => x.UsuarioId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne(x => x.Organizacion).WithMany(o => o.Jugadores).HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<TutorJugador>(e =>
        {
            e.ToTable("tutor_jugador");
            e.HasKey(x => new { x.TutorUsuarioId, x.JugadorId });
            e.HasOne(x => x.Tutor).WithMany().HasForeignKey(x => x.TutorUsuarioId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Jugador).WithMany().HasForeignKey(x => x.JugadorId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Equipo>(e =>
        {
            e.ToTable("equipo");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.Tipo).HasDefaultValue(EquipoTipo.Equipo);
            e.Property(x => x.Categoria).HasMaxLength(20);
            e.ToTable(t => t.HasCheckConstraint("ck_equipo_categoria", "categoria IS NULL OR categoria IN ('BENJAMIN','ALEVIN','INFANTIL','CADETE','JUNIOR','ABSOLUTO','VETERANOS')"));
            e.HasIndex(x => new { x.OrganizacionId, x.Nombre }).IsUnique();
            e.HasOne(x => x.Organizacion).WithMany(o => o.Equipos).HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<EquipoMiembro>(e =>
        {
            e.ToTable("equipo_miembro");
            e.HasKey(x => new { x.EquipoId, x.JugadorId });
            e.Property(x => x.FechaAlta).HasDefaultValueSql("CAST(SYSDATETIME() AS date)");
            e.HasOne(x => x.Equipo).WithMany(q => q.Miembros).HasForeignKey(x => x.EquipoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Jugador).WithMany().HasForeignKey(x => x.JugadorId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<EntrenadorEquipo>(e =>
        {
            e.ToTable("entrenador_equipo");
            e.HasKey(x => new { x.EquipoId, x.UsuarioId });
            e.HasOne(x => x.Equipo).WithMany().HasForeignKey(x => x.EquipoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Usuario).WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Entreno>(e =>
        {
            e.ToTable("entreno", t =>
            {
                t.HasCheckConstraint("ck_entreno_duracion", "[duracion_min] IS NULL OR [duracion_min] BETWEEN 5 AND 600");
            });
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.Lugar).HasMaxLength(120);
            e.Property(x => x.Notas).HasMaxLength(1000);
            e.HasIndex(x => new { x.EquipoId, x.FechaHora });
            e.HasOne(x => x.Equipo).WithMany().HasForeignKey(x => x.EquipoId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<ConsentimientoTutor>(e =>
        {
            e.ToTable("consentimiento_tutor");
            e.HasKey(x => x.JugadorId);
            e.Property(x => x.OtorgadoEn).HasDefaultValueSql(now);
            e.Property(x => x.VersionTexto).HasMaxLength(20);
            e.HasOne(x => x.Jugador).WithMany().HasForeignKey(x => x.JugadorId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<SolicitudPresentacion>(e =>
        {
            e.ToTable("solicitud_presentacion", t => t.HasCheckConstraint("ck_solicitud_presentacion_segmento", "[segmento] IN ('PADEL', 'TENIS', 'CLUBES', 'ESCUELAS', 'AYUNTAMIENTOS')"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreadoEn).HasDefaultValueSql(now);
            e.Property(x => x.Segmento).HasMaxLength(20);
            e.Property(x => x.Nombre).HasMaxLength(160);
            e.Property(x => x.Email).HasMaxLength(254);
            e.Property(x => x.Entidad).HasMaxLength(200);
            e.Property(x => x.Telefono).HasMaxLength(40);
            e.Property(x => x.Mensaje).HasMaxLength(2000);
            e.Property(x => x.Origen).HasMaxLength(200);
            e.HasIndex(x => new { x.Email, x.CreadoEn });
        });
        mb.Entity<TextoLegal>(e =>
        {
            e.ToTable("texto_legal", t => t.HasCheckConstraint("ck_texto_legal_proceso", "[proceso] IN ('ALTA_JUGADOR', 'INVITACION_TUTOR', 'INSCRIPCION_LIGA', 'USO_IMAGEN')"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreadoEn).HasDefaultValueSql(now);
            e.Property(x => x.ActualizadoEn).HasDefaultValueSql(now);
            e.Property(x => x.Titulo).HasMaxLength(200);
            e.Property(x => x.Contenido).HasColumnType("nvarchar(max)");
            e.Property(x => x.Proceso).HasMaxLength(30);
            e.HasIndex(x => new { x.OrganizacionId, x.Proceso, x.Activo });
            e.HasOne(x => x.Organizacion).WithMany().HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<TextoLegalVersion>(e =>
        {
            e.ToTable("texto_legal_version");
            e.HasKey(x => new { x.TextoLegalId, x.Version });
            e.Property(x => x.CreadoEn).HasDefaultValueSql(now);
            e.Property(x => x.Titulo).HasMaxLength(200);
            e.Property(x => x.Contenido).HasColumnType("nvarchar(max)");
            e.HasOne(x => x.TextoLegal).WithMany(x => x.Versiones).HasForeignKey(x => x.TextoLegalId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<AceptacionTextoLegal>(e =>
        {
            e.ToTable("aceptacion_texto_legal");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.AceptadoEn).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.JugadorId, x.TextoLegalId, x.Version }).IsUnique();
            e.HasOne(x => x.TextoLegal).WithMany().HasForeignKey(x => x.TextoLegalId).OnDelete(DeleteBehavior.NoAction);
            // Sin cascada desde jugador: SQL Server no admite varias rutas de borrado en cascada.
            e.HasOne(x => x.Jugador).WithMany().HasForeignKey(x => x.JugadorId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Notificacion>(e =>
        {
            e.ToTable("notificacion", t => t.HasCheckConstraint("ck_notificacion_email_estado", "[email_estado] IN ('PENDIENTE', 'ENVIADO', 'ERROR', 'OMITIDO')"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.Tipo).HasMaxLength(60);
            e.Property(x => x.Titulo).HasMaxLength(200);
            e.Property(x => x.EmailEstado).HasMaxLength(12).HasDefaultValue(Notificacion.EmailPendiente);
            e.HasIndex(x => new { x.UsuarioId, x.CreatedAt });
            e.HasOne(x => x.Usuario).WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<NotificacionPreferencia>(e =>
        {
            e.ToTable("notificacion_preferencia");
            e.HasKey(x => new { x.UsuarioId, x.Tipo });
            e.Property(x => x.Tipo).HasMaxLength(60);
            e.HasOne(x => x.Usuario).WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Convocatoria>(e =>
        {
            e.ToTable("convocatoria");
            e.HasKey(x => new { x.EncuentroId, x.JugadorId });
            e.HasOne(x => x.Encuentro).WithMany().HasForeignKey(x => x.EncuentroId).OnDelete(DeleteBehavior.Cascade);
            // Sin cascada desde jugador/equipo: SQL Server no admite varias rutas de borrado en cascada.
            e.HasOne(x => x.Jugador).WithMany().HasForeignKey(x => x.JugadorId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne(x => x.Equipo).WithMany().HasForeignKey(x => x.EquipoId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Competicion>(e =>
        {
            e.ToTable("competicion", t => t.HasCheckConstraint("ck_competicion_fechas",
                "[fecha_fin] IS NULL OR [fecha_inicio] IS NULL OR [fecha_fin] >= [fecha_inicio]"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.Property(x => x.Formato).HasDefaultValue(CompeticionFormato.Liga);
            e.Property(x => x.Estado).HasDefaultValue(CompeticionEstado.Borrador);
            e.Property(x => x.Visibilidad).HasDefaultValue(CompeticionVisibilidad.Publica);
            e.Property(x => x.PuntosVictoria).HasDefaultValue((short)3);
            e.Property(x => x.PuntosEmpate).HasDefaultValue((short)1);
            e.Property(x => x.PuntosDerrota).HasDefaultValue((short)0);
            e.Property(x => x.Desempate).HasMaxLength(80).HasDefaultValue("DIF_PARTIDOS,DIF_SETS,DIF_JUEGOS");
            e.Property(x => x.CategoriaEquipo).HasMaxLength(20);
            e.HasOne(x => x.Organizacion).WithMany().HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Organizador).WithMany().HasForeignKey(x => x.OrganizadorId).OnDelete(DeleteBehavior.Restrict);
        });

        mb.Entity<CompeticionOrg>(e =>
        {
            e.ToTable("competicion_org");
            e.HasKey(x => new { x.CompeticionId, x.OrganizacionId });
            e.Property(x => x.EstadoInvitacion).HasDefaultValue(InvitacionEstado.Pendiente);
            e.Property(x => x.Invitada).HasDefaultValue(false);
            e.HasOne(x => x.Competicion).WithMany(c => c.Organizaciones).HasForeignKey(x => x.CompeticionId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Organizacion).WithMany().HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<AsignacionRol>(e =>
        {
            e.ToTable("asignacion_rol");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.UsuarioId, x.RolId, x.OrganizacionId, x.CompeticionId }).IsUnique()
                .HasDatabaseName("uq_asignacion_rol"); // los NULL cuentan como iguales en índices únicos de SQL Server
            e.HasOne(x => x.Usuario).WithMany(u => u.Asignaciones).HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Rol).WithMany().HasForeignKey(x => x.RolId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Organizacion).WithMany().HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Competicion).WithMany().HasForeignKey(x => x.CompeticionId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Invitacion>(e =>
        {
            e.ToTable("invitacion");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.CaducaEn).HasDefaultValueSql("DATEADD(day, 30, SYSDATETIMEOFFSET())");
            e.Property(x => x.Parentesco).HasMaxLength(40);
            e.Property(x => x.NombreContacto).HasMaxLength(160);
            e.Property(x => x.TelefonoContacto).HasMaxLength(40);
            e.HasIndex(x => x.Email).HasFilter("[aplicada_en] IS NULL").HasDatabaseName("idx_invitacion_email");
            e.HasOne<Competicion>().WithMany().HasForeignKey(x => x.CompeticionId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne(x => x.Organizacion).WithMany().HasForeignKey(x => x.OrganizacionId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Rol).WithMany().HasForeignKey(x => x.RolId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Jugador).WithMany().HasForeignKey(x => x.JugadorId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Categoria>(e =>
        {
            e.ToTable("categoria", t => t.HasCheckConstraint("ck_categoria_edades",
                "[edad_max] IS NULL OR [edad_min] IS NULL OR [edad_max] >= [edad_min]"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.HasIndex(x => new { x.CompeticionId, x.Nombre }).IsUnique();
            e.HasOne(x => x.Competicion).WithMany(c => c.Categorias).HasForeignKey(x => x.CompeticionId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Inscripcion>(e =>
        {
            e.ToTable("inscripcion");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Fecha).HasDefaultValueSql(now);
            e.Property(x => x.Estado).HasDefaultValue(InscripcionEstado.Pendiente);
            e.HasIndex(x => new { x.CategoriaId, x.EquipoId }).IsUnique();
            e.HasOne(x => x.Categoria).WithMany(c => c.Inscripciones).HasForeignKey(x => x.CategoriaId).OnDelete(DeleteBehavior.Cascade);
            // Evita doble ruta de cascada (organización → equipo y organización → competición → categoría).
            e.HasOne(x => x.Equipo).WithMany().HasForeignKey(x => x.EquipoId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Jornada>(e =>
        {
            e.ToTable("jornada");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Fase).HasDefaultValue(JornadaFase.Liga);
            e.HasIndex(x => new { x.CategoriaId, x.Fase, x.Grupo, x.Numero }).IsUnique().HasFilter(null);
            e.HasOne(x => x.Categoria).WithMany(c => c.Jornadas).HasForeignKey(x => x.CategoriaId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Encuentro>(e =>
        {
            e.ToTable("encuentro", t => t.HasCheckConstraint("ck_encuentro_distintos",
                "[local_inscripcion_id] <> [visitante_inscripcion_id]"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.Property(x => x.Estado).HasDefaultValue(EncuentroEstado.Programado);
            e.Property(x => x.Sede).HasMaxLength(120);
            e.Property(x => x.PistaTexto).HasColumnName("pista").HasMaxLength(60);
            e.HasOne(x => x.Jornada).WithMany(j => j.Encuentros).HasForeignKey(x => x.JornadaId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.LocalInscripcion).WithMany().HasForeignKey(x => x.LocalInscripcionId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.VisitanteInscripcion).WithMany().HasForeignKey(x => x.VisitanteInscripcionId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Pista).WithMany().HasForeignKey(x => x.PistaId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Partido>(e =>
        {
            e.ToTable("partido");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.HasIndex(x => new { x.EncuentroId, x.Orden }).IsUnique();
            e.HasOne(x => x.Encuentro).WithMany(en => en.Partidos).HasForeignKey(x => x.EncuentroId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<PartidoJugador>(e =>
        {
            e.ToTable("partido_jugador");
            e.HasKey(x => new { x.PartidoId, x.JugadorId });
            e.HasOne(x => x.Partido).WithMany(p => p.Jugadores).HasForeignKey(x => x.PartidoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Jugador).WithMany().HasForeignKey(x => x.JugadorId).OnDelete(DeleteBehavior.Restrict);
        });

        mb.Entity<SetPartido>(e =>
        {
            e.ToTable("set_partido");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.HasIndex(x => new { x.PartidoId, x.Numero }).IsUnique();
            e.HasOne(x => x.Partido).WithMany(p => p.Sets).HasForeignKey(x => x.PartidoId).OnDelete(DeleteBehavior.Cascade);
        });

        // Vista de clasificación: se crea con SQL en la migración inicial (3 pts victoria, 1 empate).
        mb.Entity<Clasificacion>().HasNoKey().ToView("clasificacion");

        // Todos los nombres de tablas/columnas/índices en snake_case, como el esquema original.
        foreach (var entity in mb.Model.GetEntityTypes())
        {
            foreach (var p in entity.GetProperties())
                p.SetColumnName(Snake(p.Name));
            foreach (var k in entity.GetKeys())
                if (k.IsPrimaryKey()) k.SetName("pk_" + entity.GetTableName());
        }
    }

    public override Task<int> SaveChangesAsync(CancellationToken ct = default)
    {
        var ahora = DateTimeOffset.UtcNow;
        foreach (var entry in ChangeTracker.Entries().Where(e => e.State == EntityState.Modified))
        {
            switch (entry.Entity)
            {
                case Usuario u: u.UpdatedAt = ahora; break;
                case Competicion c: c.UpdatedAt = ahora; break;
                case Encuentro en: en.UpdatedAt = ahora; break;
            }
        }
        return base.SaveChangesAsync(ct);
    }

    internal static string Snake(string s) =>
        Regex.Replace(s, "(?<=[a-z0-9])(?=[A-Z])", "_").ToLowerInvariant();
}

public sealed class UpperSnakeEnumConverter<T> : ValueConverter<T, string> where T : struct, Enum
{
    public UpperSnakeEnumConverter() : base(v => ToDb(v), s => FromDb(s)) { }
    private static string ToDb(T v) => AppDbContextBase.Snake(v.ToString()).ToUpperInvariant();
    private static T FromDb(string s) =>
        Enum.GetValues<T>().First(v => ToDb(v) == s);
}
