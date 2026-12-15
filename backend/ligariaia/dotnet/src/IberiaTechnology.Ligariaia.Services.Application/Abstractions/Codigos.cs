using System.Text.RegularExpressions;

namespace IberiaTechnology.Ligariaia.Services.Application.Abstractions;

public static class Codigos
{
    /// <summary>Código de un enum tal y como se guarda en base de datos (p. ej. GrupoAmigos → GRUPO_AMIGOS).</summary>
    public static string ToCodigo<T>(this T valor) where T : struct, Enum =>
        Regex.Replace(valor.ToString(), "(?<=[a-z0-9])(?=[A-Z])", "_").ToUpperInvariant();
}

public static class CodigosParse
{
    /// <summary>Convierte un código de base de datos (GRUPO_AMIGOS) en su enum; null si no existe.</summary>
    public static T? DeCodigo<T>(string? codigo) where T : struct, Enum
    {
        if (string.IsNullOrWhiteSpace(codigo)) return null;
        var c = codigo.Trim().ToUpperInvariant();
        foreach (var v in Enum.GetValues<T>()) if (v.ToCodigo() == c) return v;
        return null;
    }
}
