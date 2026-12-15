using System.Text.Json;

namespace IberiaTechnology.Ligariaia.Services.Application.Notificaciones;

public sealed record NotificacionDto(Guid Id, string Tipo, string Titulo, string Cuerpo, JsonElement Datos, DateTimeOffset? LeidaAt, DateTimeOffset CreatedAt);
public sealed record PreferenciaDto(string Tipo, bool App, bool Email);
public sealed record GuardarPreferenciaRequest(bool App, bool Email);
