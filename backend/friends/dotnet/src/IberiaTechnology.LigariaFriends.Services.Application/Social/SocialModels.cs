namespace IberiaTechnology.LigariaFriends.Services.Application.Social;

public sealed record JugadorBuscadoDto(Guid Id, string Nombre, string? Provincia, string? Localidad, bool EsAmigo, bool TieneWhatsapp);
public sealed record MensajeDto(Guid Id, bool Mio, string Texto, DateTimeOffset Fecha);
public sealed record ConversacionDto(Guid ConId, string Nombre, string Ultimo, DateTimeOffset Fecha, int SinLeer);
public sealed record EnviarMensajeRequest(string Texto);
