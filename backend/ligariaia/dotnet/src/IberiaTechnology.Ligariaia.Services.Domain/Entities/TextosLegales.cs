namespace IberiaTechnology.Ligariaia.Services.Domain.Entities;

/// <summary>
/// Texto legal que define una escuela u organización (consentimiento, uso de imagen…) y que madres, padres y tutores
/// deben aceptar en el proceso indicado. Cada edición del contenido genera una versión nueva.
/// </summary>
public class TextoLegal
{
    public const string ProcesoAltaJugador = "ALTA_JUGADOR", ProcesoInvitacionTutor = "INVITACION_TUTOR",
        ProcesoInscripcionLiga = "INSCRIPCION_LIGA", ProcesoUsoImagen = "USO_IMAGEN";

    public static readonly string[] Procesos = [ProcesoAltaJugador, ProcesoInvitacionTutor, ProcesoInscripcionLiga, ProcesoUsoImagen];

    public Guid Id { get; set; }
    public Guid OrganizacionId { get; set; }
    public string Titulo { get; set; } = null!;
    public string Contenido { get; set; } = "";
    /// <summary>Uno de <see cref="Procesos"/>: el proceso en el que se envía el texto.</summary>
    public string Proceso { get; set; } = ProcesoAltaJugador;
    public bool Activo { get; set; } = true;
    /// <summary>Si es obligatorio, sin aceptarlo no se completa el proceso.</summary>
    public bool Obligatorio { get; set; } = true;
    /// <summary>Versión vigente; sube con cada cambio de título o contenido.</summary>
    public int Version { get; set; } = 1;
    public DateTimeOffset CreadoEn { get; set; }
    public DateTimeOffset ActualizadoEn { get; set; }
    public Organizacion Organizacion { get; set; } = null!;
    public List<TextoLegalVersion> Versiones { get; set; } = [];
}

/// <summary>Copia inmutable de un texto legal en una versión concreta (prueba de qué se firmó).</summary>
public class TextoLegalVersion
{
    public Guid TextoLegalId { get; set; }
    public int Version { get; set; }
    public string Titulo { get; set; } = null!;
    public string Contenido { get; set; } = "";
    public Guid? CreadoPor { get; set; }
    public DateTimeOffset CreadoEn { get; set; }
    public TextoLegal TextoLegal { get; set; } = null!;
}

/// <summary>Aceptación de una versión de un texto legal por parte de un tutor, respecto a un jugador menor.</summary>
public class AceptacionTextoLegal
{
    public Guid Id { get; set; }
    public Guid TextoLegalId { get; set; }
    public int Version { get; set; }
    public Guid JugadorId { get; set; }
    public Guid? TutorUsuarioId { get; set; }
    public DateTimeOffset AceptadoEn { get; set; }
    public TextoLegal TextoLegal { get; set; } = null!;
    public Jugador Jugador { get; set; } = null!;
}
