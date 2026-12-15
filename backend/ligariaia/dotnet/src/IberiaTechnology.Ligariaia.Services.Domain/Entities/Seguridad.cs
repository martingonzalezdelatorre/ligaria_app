using IberiaTechnology.Ligariaia.Services.Domain.Enums;
namespace IberiaTechnology.Ligariaia.Services.Domain.Entities;

public class Usuario
{
    public Guid Id { get; set; }
    public string Email { get; set; } = null!;
    public string? Nombre { get; set; }
    public string? Apellidos { get; set; }
    public string? Telefono { get; set; }
    /// <summary>Hash de la contraseña (PBKDF2 de ASP.NET Core Identity). Nulo = cuenta sin contraseña establecida.</summary>
    public string? PasswordHash { get; set; }
    public int IntentosFallidos { get; set; }
    public DateTimeOffset? BloqueadoHasta { get; set; }
    public DateTimeOffset? UltimoAcceso { get; set; }
    /// <summary>SHA-256 (hex) del token de recuperación de contraseña; el token en claro solo viaja por correo.</summary>
    public string? ResetTokenHash { get; set; }
    public DateTimeOffset? ResetExpiraEn { get; set; }
    /// <summary>Cuándo y qué versión de los términos (y del contrato de encargo) aceptó al darse de alta desde la web.</summary>
    public DateTimeOffset? TerminosAceptadosEn { get; set; }
    public string? TerminosVersion { get; set; }
    public bool Activo { get; set; } = true;
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset UpdatedAt { get; set; }
    public Jugador? Jugador { get; set; }
    public ICollection<AsignacionRol> Asignaciones { get; set; } = new List<AsignacionRol>();
}

public class Rol
{
    public short Id { get; set; }
    public string Codigo { get; set; } = null!;
    public string Nombre { get; set; } = null!;
    public ICollection<RolPermiso> Permisos { get; set; } = new List<RolPermiso>();
}

public class Permiso
{
    public int Id { get; set; }
    public string Codigo { get; set; } = null!;
    public string? Descripcion { get; set; }
}

public class RolPermiso
{
    public short RolId { get; set; }
    public int PermisoId { get; set; }
    public Rol Rol { get; set; } = null!;
    public Permiso Permiso { get; set; } = null!;
}

public class AsignacionRol
{
    public Guid Id { get; set; }
    public Guid UsuarioId { get; set; }
    public short RolId { get; set; }
    public Guid? OrganizacionId { get; set; }
    public Guid? CompeticionId { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Usuario Usuario { get; set; } = null!;
    public Rol Rol { get; set; } = null!;
    public Organizacion? Organizacion { get; set; }
    public Competicion? Competicion { get; set; }
}

public class Invitacion
{
    public Guid Id { get; set; }
    public Guid OrganizacionId { get; set; }
    public string Email { get; set; } = null!;
    public short RolId { get; set; }
    public Guid? JugadorId { get; set; }
    /// <summary>Si no es nulo, es una invitación de co-organizador de esa liga.</summary>
    public Guid? CompeticionId { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public DateTimeOffset? AplicadaEn { get; set; }
    public DateTimeOffset CaducaEn { get; set; }
    /// <summary>Invitación de tutor: parentesco y datos de contacto indicados por la escuela.</summary>
    public string? Parentesco { get; set; }
    public string? NombreContacto { get; set; }
    public string? TelefonoContacto { get; set; }
    public Organizacion Organizacion { get; set; } = null!;
    public Rol Rol { get; set; } = null!;
    public Jugador? Jugador { get; set; }
}
