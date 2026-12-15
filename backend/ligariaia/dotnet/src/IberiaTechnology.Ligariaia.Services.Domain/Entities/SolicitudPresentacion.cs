namespace IberiaTechnology.Ligariaia.Services.Domain.Entities;

/// <summary>Solicitud de presentación comercial enviada desde el formulario público de la web.</summary>
public class SolicitudPresentacion
{
    public static readonly string[] Segmentos = ["PADEL", "TENIS", "CLUBES", "ESCUELAS", "AYUNTAMIENTOS"];

    public Guid Id { get; set; }
    public DateTimeOffset CreadoEn { get; set; }
    public string Segmento { get; set; } = null!;
    public string Nombre { get; set; } = null!;
    public string Email { get; set; } = null!;
    public string? Entidad { get; set; }
    public string? Telefono { get; set; }
    public string? Mensaje { get; set; }
    public bool Consentimiento { get; set; }
    public string? Origen { get; set; }
}
