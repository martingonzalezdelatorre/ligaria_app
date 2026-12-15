namespace IberiaTechnology.LigariaFriends.Services.Application.Perfil;

public sealed record AjustesDto(string Email, string Nombre, string Apellidos, string Localidad, string Provincia, string Telefono,
    bool RankingGlobal, bool RankingProvincia, bool RankingLocalidad, bool Notificaciones, bool Buscable, bool TelefonoVisible);
public sealed record GuardarDatosRequest(string? Nombre, string? Apellidos, string? Localidad, string? Provincia, string? Telefono);
public sealed record PreferenciaRequest(string Preferencia, bool Valor);
