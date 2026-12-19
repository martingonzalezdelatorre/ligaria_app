namespace IberiaTechnology.Ligariaia.Services.Application.Derechos;

public sealed record ConsentimientoDto(Guid JugadorId, Guid? OrganizacionId, string Nombre, string? Apellidos, DateOnly FechaNacimiento,
    bool Requerido, string Estado, DateTimeOffset? OtorgadoEn, DateTimeOffset? RetiradoEn,
    string? VersionTexto = null, string? EscuelaNombre = null, string? EscuelaCif = null, string? EscuelaDireccion = null,
    string? EscuelaEmail = null, bool SoyTutor = false);

/// <summary>Versión vigente del texto de consentimiento que se muestra al tutor y queda registrada al aceptarlo.
/// Cámbiala cada vez que se modifique el texto legal (en la app: consentimiento_texto.dart).</summary>
public static class ConsentimientoTexto
{
    public const string Version = "2026-12-v1";
}

public sealed record PerfilDto(string Nombre, string Telefono);
public sealed record GuardarPerfilRequest(string? Nombre, string? Telefono);

public sealed record OrganizacionDto(Guid Id, string Nombre, string Cif, string Ciudad, string Direccion, string CodigoPostal,
    string Provincia, string Telefono, string EmailContacto, string Web);
public sealed record GuardarOrganizacionRequest(string? Nombre, string? Cif, string? Ciudad, string? Direccion, string? CodigoPostal,
    string? Provincia, string? Telefono, string? EmailContacto, string? Web);
