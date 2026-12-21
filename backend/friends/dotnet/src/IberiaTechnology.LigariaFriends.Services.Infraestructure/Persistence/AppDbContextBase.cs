using System.Text.RegularExpressions;
using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Entities;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;

/// <summary>Modelo de datos de Ligaria Friends (code first). Los nombres van en snake_case, como el esquema original de Supabase.</summary>
public abstract class AppDbContextBase : DbContext, IAppDbContext
{
    protected AppDbContextBase(DbContextOptions options) : base(options) { }

    public DbSet<Usuario> Usuarios => Set<Usuario>();
    public DbSet<Comercio> Comercios => Set<Comercio>();
    public DbSet<Producto> Productos => Set<Producto>();
    public DbSet<Pista> Pistas => Set<Pista>();
    public DbSet<Reserva> Reservas => Set<Reserva>();
    public DbSet<ReservaBloque> ReservaBloques => Set<ReservaBloque>();
    public DbSet<FranjaPista> FranjasPista => Set<FranjaPista>();
    public DbSet<ExcepcionPista> ExcepcionesPista => Set<ExcepcionPista>();
    public DbSet<TarifaClub> TarifasClub => Set<TarifaClub>();
    public DbSet<Pedido> Pedidos => Set<Pedido>();
    public DbSet<Notificacion> Notificaciones => Set<Notificacion>();
    public DbSet<NotificacionPreferencia> NotificacionesPreferencias => Set<NotificacionPreferencia>();
    public DbSet<Grupo> Grupos => Set<Grupo>();
    public DbSet<GrupoMiembro> GruposMiembros => Set<GrupoMiembro>();
    public DbSet<Contacto> Contactos => Set<Contacto>();
    public DbSet<Mensaje> Mensajes => Set<Mensaje>();
    public DbSet<Liga> Ligas => Set<Liga>();
    public DbSet<Participante> Participantes => Set<Participante>();
    public DbSet<ParticipanteJugador> ParticipantesJugadores => Set<ParticipanteJugador>();
    public DbSet<Partido> Partidos => Set<Partido>();
    public DbSet<SetPartido> SetsPartido => Set<SetPartido>();
    public DbSet<ResultadoPuntos> ResultadosPuntos => Set<ResultadoPuntos>();
    public DbSet<Amistoso> Amistosos => Set<Amistoso>();
    public DbSet<AmistosoJugador> AmistososJugadores => Set<AmistosoJugador>();
    public DbSet<SetAmistoso> SetsAmistoso => Set<SetAmistoso>();
    public DbSet<ResultadoPuntosAmistoso> ResultadosPuntosAmistoso => Set<ResultadoPuntosAmistoso>();
    public DbSet<ResultadoConfirmacion> Confirmaciones => Set<ResultadoConfirmacion>();
    public DbSet<BorradoAutorizacion> BorradoAutorizaciones => Set<BorradoAutorizacion>();
    public DbSet<MarcadorVivo> Marcadores => Set<MarcadorVivo>();

    protected override void ConfigureConventions(ModelConfigurationBuilder cb)
    {
        // Los enums se guardan como texto en MAYÚSCULAS_CON_GUION_BAJO (mismos valores que en Supabase).
        cb.Properties<CuentaTipo>().HaveConversion<UpperSnakeEnumConverter<CuentaTipo>>().HaveMaxLength(30);
        cb.Properties<ManoTipo>().HaveConversion<UpperSnakeEnumConverter<ManoTipo>>().HaveMaxLength(30);
        cb.Properties<RolGrupo>().HaveConversion<UpperSnakeEnumConverter<RolGrupo>>().HaveMaxLength(30);
        cb.Properties<OrigenReserva>().HaveConversion<UpperSnakeEnumConverter<OrigenReserva>>().HaveMaxLength(30);
        cb.Properties<ComercioTipo>().HaveConversion<UpperSnakeEnumConverter<ComercioTipo>>().HaveMaxLength(30);
        cb.Properties<Deporte>().HaveConversion<UpperSnakeEnumConverter<Deporte>>().HaveMaxLength(30);
        cb.Properties<Modalidad>().HaveConversion<UpperSnakeEnumConverter<Modalidad>>().HaveMaxLength(30);
        cb.Properties<Incidencia>().HaveConversion<UpperSnakeEnumConverter<Incidencia>>().HaveMaxLength(30);
        cb.Properties<LigaEstado>().HaveConversion<UpperSnakeEnumConverter<LigaEstado>>().HaveMaxLength(30);
        cb.Properties<PartidoEstado>().HaveConversion<UpperSnakeEnumConverter<PartidoEstado>>().HaveMaxLength(30);
        cb.Properties<Lado>().HaveConversion<UpperSnakeEnumConverter<Lado>>().HaveMaxLength(30);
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
            e.Property(x => x.Email).IsRequired().HasMaxLength(254);
            e.Property(x => x.Nombre).HasMaxLength(120);
            e.Property(x => x.Apellidos).HasMaxLength(80);
            e.Property(x => x.Apodo).HasMaxLength(60);
            e.Property(x => x.AvatarUrl).HasMaxLength(500);
            e.Property(x => x.Nivel).HasMaxLength(40);
            e.Property(x => x.Telefono).HasMaxLength(20);
            e.Property(x => x.Localidad).HasMaxLength(80);
            e.Property(x => x.Provincia).HasMaxLength(80);
            e.Property(x => x.PasswordHash).HasMaxLength(500);
            e.Property(x => x.ResetTokenHash).HasMaxLength(64);
            e.Property(x => x.VerificacionTokenHash).HasMaxLength(64);
            e.Property(x => x.TipoCuenta).HasDefaultValue(CuentaTipo.Jugador);
            e.Property(x => x.Buscable).HasDefaultValue(true);
            e.Property(x => x.Notificaciones).HasDefaultValue(true);
            e.Property(x => x.IntentosFallidos).HasDefaultValue(0);
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
        });

        mb.Entity<Comercio>(e =>
        {
            e.ToTable("comercio");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Nombre).HasMaxLength(160);
            e.Property(x => x.Descripcion).HasMaxLength(1000);
            e.Property(x => x.Ciudad).HasMaxLength(120);
            e.Property(x => x.Direccion).HasMaxLength(250);
            e.Property(x => x.Telefono).HasMaxLength(30);
            e.Property(x => x.ZonaHoraria).HasMaxLength(60);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.Tipo);
            e.HasIndex(x => x.OwnerId);
            e.HasOne(x => x.Owner).WithMany().HasForeignKey(x => x.OwnerId).OnDelete(DeleteBehavior.SetNull);
        });

        mb.Entity<Producto>(e =>
        {
            e.ToTable("producto", t => t.HasCheckConstraint("ck_producto_precio", "[precio] >= 0"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Nombre).HasMaxLength(160);
            e.Property(x => x.Categoria).HasMaxLength(80);
            e.Property(x => x.Descripcion).HasMaxLength(1000);
            e.Property(x => x.ImagenUrl).HasMaxLength(500);
            e.Property(x => x.Precio).HasColumnType("decimal(10,2)");
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.ComercioId);
            e.HasOne(x => x.Comercio).WithMany().HasForeignKey(x => x.ComercioId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Pista>(e =>
        {
            e.ToTable("pista", t => { t.HasCheckConstraint("ck_pista_precio", "[precio_hora] >= 0"); t.HasCheckConstraint("ck_pista_duracion", "[duracion_min] IN (60, 90)"); });
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Nombre).HasMaxLength(120);
            e.Property(x => x.Deporte).HasMaxLength(40);
            e.Property(x => x.PrecioHora).HasColumnType("decimal(10,2)");
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.ComercioId);
            e.HasOne(x => x.Comercio).WithMany().HasForeignKey(x => x.ComercioId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Reserva>(e =>
        {
            e.ToTable("reserva", t => t.HasCheckConstraint("ck_reserva_precio", "[precio] >= 0"));
            e.Property(x => x.Precio).HasColumnType("decimal(10,2)");
            e.Property(x => x.NombreCliente).HasMaxLength(120);
            e.HasMany(x => x.Bloques).WithOne().HasForeignKey(x => x.ReservaId).OnDelete(DeleteBehavior.Cascade);
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.PistaId, x.Inicio }).IsUnique();
            e.HasIndex(x => new { x.UsuarioId, x.Inicio });
            e.HasOne(x => x.Pista).WithMany().HasForeignKey(x => x.PistaId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<ReservaBloque>(e =>
        {
            e.ToTable("reserva_bloque");
            e.HasKey(x => new { x.PistaId, x.Inicio });
        });

        mb.Entity<FranjaPista>(e =>
        {
            e.ToTable("franja_pista", t => t.HasCheckConstraint("ck_franja_horas", "[dia_semana] BETWEEN 1 AND 7 AND [desde_min] >= 0 AND [hasta_min] <= 1440 AND [desde_min] < [hasta_min]"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.PrecioHora).HasColumnType("decimal(10,2)");
            e.HasIndex(x => new { x.PistaId, x.DiaSemana });
            e.HasOne<Pista>().WithMany().HasForeignKey(x => x.PistaId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<TarifaClub>(e =>
        {
            e.ToTable("tarifa_club", t => t.HasCheckConstraint("ck_tarifa_horas", "[dias] BETWEEN 1 AND 127 AND [desde_min] >= 0 AND [hasta_min] <= 1440 AND [desde_min] < [hasta_min] AND [precio_hora] >= 0"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Nombre).HasMaxLength(60);
            e.Property(x => x.Deporte).HasMaxLength(20);
            e.Property(x => x.PrecioHora).HasColumnType("decimal(10,2)");
            e.HasIndex(x => x.ComercioId);
            e.HasOne<Comercio>().WithMany().HasForeignKey(x => x.ComercioId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<ExcepcionPista>(e =>
        {
            e.ToTable("excepcion_pista", t => t.HasCheckConstraint("ck_excepcion_horas", "[desde_min] >= 0 AND [hasta_min] <= 1440 AND [desde_min] < [hasta_min]"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.PrecioHora).HasColumnType("decimal(10,2)");
            e.Property(x => x.Motivo).HasMaxLength(120);
            e.HasIndex(x => new { x.PistaId, x.Fecha });
            e.HasOne<Pista>().WithMany().HasForeignKey(x => x.PistaId).OnDelete(DeleteBehavior.Cascade);
        });

        // El producto puede borrarse sin perder el pedido: lo desvincula la aplicación (SQL Server no admite SET NULL aquí por las rutas de cascada).
        mb.Entity<Pedido>(e =>
        {
            e.ToTable("pedido", t => { t.HasCheckConstraint("ck_pedido_cantidad", "[cantidad] BETWEEN 1 AND 99"); t.HasCheckConstraint("ck_pedido_precio", "[precio_unitario] >= 0"); });
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.ProductoNombre).HasMaxLength(160);
            e.Property(x => x.PrecioUnitario).HasColumnType("decimal(10,2)");
            e.Property(x => x.Nota).HasMaxLength(500);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.ComercioId, x.CreatedAt });
            e.HasIndex(x => new { x.UsuarioId, x.CreatedAt });
            e.HasIndex(x => x.ProductoId);
            e.HasOne(x => x.Comercio).WithMany().HasForeignKey(x => x.ComercioId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Producto>().WithMany().HasForeignKey(x => x.ProductoId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne(x => x.Usuario).WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Grupo>(e =>
        {
            e.ToTable("grupo");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Nombre).HasMaxLength(60);
            e.Property(x => x.Descripcion).HasMaxLength(500);
            e.Property(x => x.CodigoInvitacion).HasMaxLength(10);
            e.HasIndex(x => x.CodigoInvitacion).IsUnique();
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            // SQL Server no admite varias rutas de cascada/SET NULL: la aplicación anula CreadoPor al borrar la cuenta.
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.CreadoPor).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<GrupoMiembro>(e =>
        {
            e.ToTable("grupo_miembro");
            e.HasKey(x => new { x.GrupoId, x.UsuarioId });
            e.Property(x => x.Alias).HasMaxLength(60);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.UsuarioId);
            e.HasOne(x => x.Grupo).WithMany(g => g.Miembros).HasForeignKey(x => x.GrupoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Usuario).WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<Contacto>(e =>
        {
            e.ToTable("contacto");
            e.HasKey(x => new { x.UsuarioId, x.ContactoId });
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.ContactoId);
            e.ToTable(t => t.HasCheckConstraint("ck_contacto_distinto", "[usuario_id] <> [contacto_id]"));
            e.HasOne(x => x.Usuario).WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.Cascade);
            // Dos rutas de cascada al mismo usuario no son válidas en SQL Server: la otra la borra la aplicación.
            e.HasOne(x => x.ContactoUsuario).WithMany().HasForeignKey(x => x.ContactoId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Mensaje>(e =>
        {
            e.ToTable("mensaje", t => t.HasCheckConstraint("ck_mensaje_distinto", "[de] <> [para]"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Texto).HasMaxLength(1000);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.Para, x.CreatedAt });
            e.HasIndex(x => new { x.De, x.CreatedAt });
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.De).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.Para).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Liga>(e =>
        {
            e.ToTable("liga", t =>
            {
                t.HasCheckConstraint("ck_liga_sets", "[sets_para_ganar] BETWEEN 1 AND 3");
                t.HasCheckConstraint("ck_liga_puntos", "[puntos_victoria] >= 0");
                t.HasCheckConstraint("ck_liga_puntos_juego", "[puntos_juego] IN (11, 15, 21)");
            });
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.PuntosJuego).HasDefaultValue(11).HasSentinel(11);
            e.Property(x => x.Nombre).HasMaxLength(80);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.GrupoId);
            e.HasOne(x => x.Grupo).WithMany().HasForeignKey(x => x.GrupoId).OnDelete(DeleteBehavior.Cascade);
            // Quien la creó no se puede borrar con ligas a su nombre: la cuenta se anula en la aplicación.
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.CreadoPor).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Participante>(e =>
        {
            e.ToTable("participante");
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Nombre).HasMaxLength(60);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.LigaId, x.Nombre }).IsUnique();
            e.HasOne(x => x.Liga).WithMany().HasForeignKey(x => x.LigaId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<ParticipanteJugador>(e =>
        {
            e.ToTable("participante_jugador");
            e.HasKey(x => new { x.ParticipanteId, x.UsuarioId });
            e.HasIndex(x => new { x.LigaId, x.UsuarioId }).IsUnique();   // nadie en dos participantes de una liga
            e.HasIndex(x => x.UsuarioId);
            e.HasOne(x => x.Participante).WithMany(p => p.Jugadores).HasForeignKey(x => x.ParticipanteId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Partido>(e =>
        {
            e.ToTable("partido", t =>
            {
                t.HasCheckConstraint("ck_partido_distintos", "[local_id] <> [visitante_id]");
                t.HasCheckConstraint("ck_partido_ronda", "[ronda] >= 1");
            });
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Lugar).HasMaxLength(200);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.LigaId);
            e.HasIndex(x => x.LocalId);
            e.HasIndex(x => x.VisitanteId);
            e.HasOne(x => x.Liga).WithMany().HasForeignKey(x => x.LigaId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Local).WithMany().HasForeignKey(x => x.LocalId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne(x => x.Visitante).WithMany().HasForeignKey(x => x.VisitanteId).OnDelete(DeleteBehavior.NoAction);
            e.HasMany(x => x.Sets).WithOne().HasForeignKey(s => s.PartidoId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<SetPartido>(e =>
        {
            e.ToTable("set_partido", t => t.HasCheckConstraint("ck_set_numero", "[numero] BETWEEN 1 AND 5"));
            e.HasKey(x => new { x.PartidoId, x.Numero });
        });

        mb.Entity<ResultadoPuntos>(e =>
        {
            e.ToTable("resultado_puntos");
            e.HasKey(x => x.PartidoId);
            e.Property(x => x.Puntos).HasMaxLength(800);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasOne<Partido>().WithOne().HasForeignKey<ResultadoPuntos>(x => x.PartidoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.RegistradoPor).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<Amistoso>(e =>
        {
            e.ToTable("amistoso", t => t.HasCheckConstraint("ck_amistoso_sets", "[sets_para_ganar] BETWEEN 1 AND 3"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Lugar).HasMaxLength(200);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.GrupoId);
            e.HasIndex(x => x.CreadoPor);
            e.HasOne<Grupo>().WithMany().HasForeignKey(x => x.GrupoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.CreadoPor).OnDelete(DeleteBehavior.NoAction);
            e.HasMany(x => x.Jugadores).WithOne().HasForeignKey(j => j.AmistosoId).OnDelete(DeleteBehavior.Cascade);
            e.HasMany(x => x.Sets).WithOne().HasForeignKey(s => s.AmistosoId).OnDelete(DeleteBehavior.Cascade);
        });

        mb.Entity<AmistosoJugador>(e =>
        {
            e.ToTable("amistoso_jugador");
            e.HasKey(x => new { x.AmistosoId, x.UsuarioId });
            e.HasIndex(x => x.UsuarioId);
            e.HasOne(x => x.Usuario).WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.NoAction);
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

        mb.Entity<SetAmistoso>(e =>
        {
            e.ToTable("set_amistoso", t => t.HasCheckConstraint("ck_set_amistoso_numero", "[numero] BETWEEN 1 AND 5"));
            e.HasKey(x => new { x.AmistosoId, x.Numero });
        });

        mb.Entity<ResultadoPuntosAmistoso>(e =>
        {
            e.ToTable("resultado_puntos_amistoso");
            e.HasKey(x => x.AmistosoId);
            e.Property(x => x.Puntos).HasMaxLength(800);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasOne<Amistoso>().WithOne().HasForeignKey<ResultadoPuntosAmistoso>(x => x.AmistosoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.RegistradoPor).OnDelete(DeleteBehavior.NoAction);
        });

        // Las tablas «de amistoso o de partido» solo cascadean desde el amistoso: SQL Server no admite dos rutas de
        // cascada desde el grupo. Lo del partido (y del grupo) lo borra la aplicación al eliminar el partido o el grupo.
        mb.Entity<ResultadoConfirmacion>(e =>
        {
            e.ToTable("resultado_confirmacion", t => t.HasCheckConstraint("ck_res_conf_uno", "([amistoso_id] IS NULL AND [partido_id] IS NOT NULL) OR ([amistoso_id] IS NOT NULL AND [partido_id] IS NULL)"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.AmistosoId, x.UsuarioId }).IsUnique().HasFilter("[amistoso_id] IS NOT NULL");
            e.HasIndex(x => new { x.PartidoId, x.UsuarioId }).IsUnique().HasFilter("[partido_id] IS NOT NULL");
            e.HasIndex(x => x.UsuarioId);
            e.HasOne<Amistoso>().WithMany().HasForeignKey(x => x.AmistosoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Partido>().WithMany().HasForeignKey(x => x.PartidoId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<BorradoAutorizacion>(e =>
        {
            e.ToTable("borrado_autorizacion", t => t.HasCheckConstraint("ck_borrado_uno", "([amistoso_id] IS NULL AND [partido_id] IS NOT NULL) OR ([amistoso_id] IS NOT NULL AND [partido_id] IS NULL)"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => new { x.AmistosoId, x.UsuarioId }).IsUnique().HasFilter("[amistoso_id] IS NOT NULL");
            e.HasIndex(x => new { x.PartidoId, x.UsuarioId }).IsUnique().HasFilter("[partido_id] IS NOT NULL");
            e.HasIndex(x => x.UsuarioId);
            e.HasOne<Amistoso>().WithMany().HasForeignKey(x => x.AmistosoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Partido>().WithMany().HasForeignKey(x => x.PartidoId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.UsuarioId).OnDelete(DeleteBehavior.NoAction);
        });

        mb.Entity<MarcadorVivo>(e =>
        {
            e.ToTable("marcador_vivo", t => t.HasCheckConstraint("ck_marcador_uno", "([amistoso_id] IS NULL AND [partido_id] IS NOT NULL) OR ([amistoso_id] IS NOT NULL AND [partido_id] IS NULL)"));
            e.Property(x => x.Id).HasDefaultValueSql(newId);
            e.Property(x => x.Estado).HasMaxLength(4000);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql(now);
            e.HasIndex(x => x.AmistosoId).IsUnique().HasFilter("[amistoso_id] IS NOT NULL");
            e.HasIndex(x => x.PartidoId).IsUnique().HasFilter("[partido_id] IS NOT NULL");
            e.HasIndex(x => x.GrupoId);
            e.HasOne<Grupo>().WithMany().HasForeignKey(x => x.GrupoId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Amistoso>().WithMany().HasForeignKey(x => x.AmistosoId).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Partido>().WithMany().HasForeignKey(x => x.PartidoId).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Usuario>().WithMany().HasForeignKey(x => x.ActualizadoPor).OnDelete(DeleteBehavior.NoAction);
        });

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
                case Comercio c: c.UpdatedAt = ahora; break;
                case Pedido pe: pe.UpdatedAt = ahora; break;
                case Liga l: l.UpdatedAt = ahora; break;
                case Partido p: p.UpdatedAt = ahora; break;
                case Amistoso a: a.UpdatedAt = ahora; break;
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
