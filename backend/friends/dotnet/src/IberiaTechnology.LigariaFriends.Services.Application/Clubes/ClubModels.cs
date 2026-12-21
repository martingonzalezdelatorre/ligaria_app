namespace IberiaTechnology.LigariaFriends.Services.Application.Clubes;

public sealed record ClubDto(Guid Id, string Nombre, string? Descripcion, string? Ciudad, string? Direccion, double? Latitud, double? Longitud, string? Telefono, string ZonaHoraria);
public sealed record GuardarClubRequest(string? Nombre, string? Descripcion, string? Ciudad, string? Direccion, double? Latitud, double? Longitud, string? Telefono);
public sealed record ClubPistaDto(Guid Id, string Nombre, string Deporte, bool Cubierta, int DuracionMin, decimal PrecioHora, double? Latitud, double? Longitud, bool Activa);
public sealed record GuardarClubPistaRequest(string? Nombre, string? Deporte, bool Cubierta, int DuracionMin, decimal PrecioHora, double? Latitud, double? Longitud, bool Activa);
/// <param name="Desde">Hora local «HH:mm»; <paramref name="Hasta"/> admite «24:00».</param>
public sealed record FranjaDto(int DiaSemana, string Desde, string Hasta, decimal PrecioHora, bool Disponible);
public sealed record ExcepcionDto(Guid Id, DateOnly Fecha, string Desde, string Hasta, bool Disponible, decimal? PrecioHora, string? Motivo);
public sealed record GuardarExcepcionRequest(DateOnly Fecha, string? Desde, string? Hasta, bool Disponible, decimal? PrecioHora, string? Motivo);
public sealed record ClubReservaDto(Guid Id, Guid PistaId, string Pista, DateTimeOffset Inicio, DateTimeOffset Fin, decimal Precio, string Origen, string? Cliente);
public sealed record ClubReservarRequest(Guid PistaId, DateTimeOffset Inicio, string? NombreCliente);
