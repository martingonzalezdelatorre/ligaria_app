namespace IberiaTechnology.LigariaFriends.Services.Application.Abstractions;

/// <summary>Error de negocio o de permisos con su código HTTP (400, 403, 404, 409…).</summary>
public sealed class NegocioException(string codigo, string mensaje, int status) : Exception(mensaje)
{
    public string Codigo { get; } = codigo;
    public int Status { get; } = status;
    public static NegocioException Prohibido(string msg = "No tienes permiso para esta operación.") => new("SIN_PERMISO", msg, 403);
    public static NegocioException NoEncontrado(string msg) => new("NO_ENCONTRADO", msg, 404);
    public static NegocioException Invalido(string msg) => new("DATOS_INVALIDOS", msg, 400);
    public static NegocioException Conflicto(string cod, string msg) => new(cod, msg, 409);
}
