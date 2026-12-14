using System.Text.RegularExpressions;

namespace IberiaTechnology.LigariaFriends.Services.Application.Abstractions;

public static class Codigos
{
    /// <summary>Código de un enum tal y como se guarda en base de datos (p. ej. GrupoAmigos → GRUPO_AMIGOS).</summary>
    public static string ToCodigo<T>(this T valor) where T : struct, Enum =>
        Regex.Replace(valor.ToString(), "(?<=[a-z0-9])(?=[A-Z])", "_").ToUpperInvariant();
}
