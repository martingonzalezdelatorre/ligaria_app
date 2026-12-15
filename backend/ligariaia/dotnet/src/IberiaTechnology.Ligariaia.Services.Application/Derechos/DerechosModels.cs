namespace IberiaTechnology.Ligariaia.Services.Application.Derechos;

public sealed record ConsentimientoDto(Guid JugadorId, Guid? OrganizacionId, string Nombre, string? Apellidos, DateOnly FechaNacimiento,
    bool Requerido, string Estado, DateTimeOffset? OtorgadoEn, DateTimeOffset? RetiradoEn);

public sealed record PerfilDto(string Nombre, string Telefono);
public sealed record GuardarPerfilRequest(string? Nombre, string? Telefono);

public sealed record OrganizacionDto(Guid Id, string Nombre, string Cif, string Ciudad, string Direccion, string CodigoPostal,
    string Provincia, string Telefono, string EmailContacto, string Web);
public sealed record GuardarOrganizacionRequest(string? Nombre, string? Cif, string? Ciudad, string? Direccion, string? CodigoPostal,
    string? Provincia, string? Telefono, string? EmailContacto, string? Web);
