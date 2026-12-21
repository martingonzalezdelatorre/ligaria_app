using IberiaTechnology.LigariaFriends.Services.Domain.Enums;
namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

/// <summary>Cuenta de Friends: credenciales + perfil de jugador (o de tienda). Sustituye a <c>auth.users</c> + <c>perfil</c> de Supabase.</summary>
public class Usuario
{
    public Guid Id { get; set; }
    public string Email { get; set; } = null!;
    public CuentaTipo TipoCuenta { get; set; } = CuentaTipo.Jugador;
    public string? Nombre { get; set; }
    public string? Apellidos { get; set; }
    public string? Apodo { get; set; }
    public string? AvatarUrl { get; set; }
    public ManoTipo? ManoDominante { get; set; }
    public string? Nivel { get; set; }
    public string? Telefono { get; set; }
    public bool TelefonoVisible { get; set; }
    /// <summary>Aparece en la búsqueda de jugadores (por defecto sí).</summary>
    public bool Buscable { get; set; } = true;
    public string? Localidad { get; set; }
    public string? Provincia { get; set; }
    public bool RankingGlobal { get; set; }
    public bool RankingProvincia { get; set; }
    public bool RankingLocalidad { get; set; }
    /// <summary>Interruptor general de avisos (además de las preferencias por tipo).</summary>
    public bool Notificaciones { get; set; } = true;

    /// <summary>Hash de la contraseña (PBKDF2 de ASP.NET Core Identity). Nulo = cuenta sin contraseña establecida.</summary>
    public string? PasswordHash { get; set; }
    public int IntentosFallidos { get; set; }
    public DateTimeOffset? BloqueadoHasta { get; set; }
    public DateTimeOffset? UltimoAcceso { get; set; }
    /// <summary>SHA-256 (hex) del token de recuperación de contraseña; el token en claro solo viaja por correo.</summary>
    public string? ResetTokenHash { get; set; }
    public DateTimeOffset? ResetExpiraEn { get; set; }
    /// <summary>La cuenta no puede entrar hasta abrir el enlace enviado a su correo.</summary>
    public bool EmailVerificado { get; set; }
    /// <summary>SHA-256 (hex) del token de verificación del correo; el token en claro solo viaja por correo.</summary>
    public string? VerificacionTokenHash { get; set; }
    public DateTimeOffset? VerificacionExpiraEn { get; set; }
    public bool Activo { get; set; } = true;
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
}

/// <summary>Tienda o club de un usuario con cuenta de tipo tienda.</summary>
public class Comercio
{
    public Guid Id { get; set; }
    public string Nombre { get; set; } = null!;
    public ComercioTipo Tipo { get; set; }
    public string? Descripcion { get; set; }
    public string? Ciudad { get; set; }
    public string? Direccion { get; set; }
    public double? Latitud { get; set; }
    public double? Longitud { get; set; }
    public string? Telefono { get; set; }
    /// <summary>Zona horaria (IANA) en la que están escritas las franjas del club.</summary>
    public string ZonaHoraria { get; set; } = "Europe/Madrid";
    public Guid? OwnerId { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Usuario? Owner { get; set; }
}

/// <summary>Grupo de amigos con código de invitación.</summary>
public class Grupo
{
    public Guid Id { get; set; }
    public string Nombre { get; set; } = null!;
    public string? Descripcion { get; set; }
    public string CodigoInvitacion { get; set; } = null!;
    public Guid? CreadoPor { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public ICollection<GrupoMiembro> Miembros { get; set; } = new List<GrupoMiembro>();
}

public class GrupoMiembro
{
    public Guid GrupoId { get; set; }
    public Guid UsuarioId { get; set; }
    public RolGrupo Rol { get; set; } = RolGrupo.Miembro;
    public string? Alias { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Grupo Grupo { get; set; } = null!;
    public Usuario Usuario { get; set; } = null!;
}

/// <summary>Amistad dirigida: <c>UsuarioId</c> añadió a <c>ContactoId</c> (por invitarle a un grupo o desde la búsqueda).</summary>
public class Contacto
{
    public Guid UsuarioId { get; set; }
    public Guid ContactoId { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Usuario Usuario { get; set; } = null!;
    public Usuario ContactoUsuario { get; set; } = null!;
}

/// <summary>Mensaje interno entre dos jugadores.</summary>
public class Mensaje
{
    public Guid Id { get; set; }
    public Guid De { get; set; }
    public Guid Para { get; set; }
    public string Texto { get; set; } = null!;
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset? LeidoAt { get; set; }
}
