namespace IberiaTechnology.LigariaFriends.Services.Domain.Entities;

/// <summary>Aviso de la bandeja del usuario (y cola de email). Se crea desde los servicios al ocurrir un evento.</summary>
public class Notificacion
{
    public const string EmailPendiente = "PENDIENTE", EmailEnviado = "ENVIADO", EmailError = "ERROR", EmailOmitido = "OMITIDO";

    public Guid Id { get; set; }
    public Guid UsuarioId { get; set; }
    public string Tipo { get; set; } = null!;
    public string Titulo { get; set; } = null!;
    public string Cuerpo { get; set; } = "";
    /// <summary>JSON con la ruta lógica y los ids a los que apunta el aviso (<c>ruta</c>, <c>encuentro_id</c>…).</summary>
    public string Datos { get; set; } = "{}";
    public DateTimeOffset? LeidaAt { get; set; }
    public string EmailEstado { get; set; } = EmailPendiente;
    public short EmailIntentos { get; set; }
    public DateTimeOffset? EmailEnviadoAt { get; set; }
    public DateTimeOffset CreatedAt { get; set; }
    public Usuario Usuario { get; set; } = null!;
}

/// <summary>Preferencia de un tipo de aviso: en la app y/o por email. Sin fila, todo activado.</summary>
public class NotificacionPreferencia
{
    public Guid UsuarioId { get; set; }
    public string Tipo { get; set; } = null!;
    public bool App { get; set; } = true;
    public bool Email { get; set; } = true;
    public Usuario Usuario { get; set; } = null!;
}
