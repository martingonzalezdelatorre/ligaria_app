namespace IberiaTechnology.LigariaFriends.Services.Application.Grupos;

/// <summary>Un grupo tal como lo ve su miembro (vista <c>v_mis_grupos</c>); <c>Rol</c> es ADMIN o MIEMBRO.</summary>
public sealed record GrupoDto(Guid Id, string Nombre, string? Descripcion, string CodigoInvitacion, string Rol, int Miembros);
public sealed record MiembroDto(Guid Id, string Nombre, bool EsAdmin, bool EsYo, bool EsCreador);
public sealed record ContactoDto(Guid Id, string Nombre);
public sealed record JugadorPosibleDto(Guid Id, string Nombre, bool EsYo);

public sealed record CrearGrupoRequest(string Nombre, string? Descripcion);
public sealed record UnirseRequest(string Codigo, Guid? Invitador);
public sealed record CambiarAdminRequest(bool Admin);
public sealed record AnadirContactoRequest(Guid UsuarioId);
public sealed record InvitarEmailRequest(string Email, string UrlApp);
public sealed record CodigoDto(string Codigo);
