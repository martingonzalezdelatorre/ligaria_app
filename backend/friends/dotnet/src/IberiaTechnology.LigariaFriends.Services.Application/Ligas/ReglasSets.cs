using IberiaTechnology.LigariaFriends.Services.Application.Abstractions;
using IberiaTechnology.LigariaFriends.Services.Domain.Enums;

namespace IberiaTechnology.LigariaFriends.Services.Application.Ligas;

/// <summary>Validación de los sets de un partido (compartida por ligas y amistosos): el partido acaba justo cuando alguien llega a los sets para ganar.</summary>
public static class ReglasSets
{
    public static Lado Validar(IReadOnlyList<SetRequest>? sets, int setsParaGanar)
    {
        sets ??= [];
        if (sets.Count < setsParaGanar || sets.Count > 2 * setsParaGanar - 1)
            throw NegocioException.Invalido($"Nº de sets no válido (entre {setsParaGanar} y {2 * setsParaGanar - 1}).");
        int sl = 0, sv = 0, n = 0;
        foreach (var s in sets)
        {
            n++;
            if (s.Local == s.Visitante || s.Local is < 0 or > 99 || s.Visitante is < 0 or > 99 || s.TbLocal is < 0 || s.TbVisitante is < 0)
                throw NegocioException.Invalido($"Set {n} no válido.");
            if (sl == setsParaGanar || sv == setsParaGanar) throw NegocioException.Invalido($"El partido ya estaba decidido antes del set {n}.");
            if (s.Local > s.Visitante) sl++; else sv++;
        }
        if (sl != setsParaGanar && sv != setsParaGanar) throw NegocioException.Invalido($"Ningún lado llega a {setsParaGanar} sets ganados.");
        return sl > sv ? Lado.Local : Lado.Visitante;
    }

    /// <summary>Formato de un set para mostrar: «6-4», o «7-6 (7-5)» con tiebreak.</summary>
    public static string Formato(int local, int visitante, int? tbLocal = null, int? tbVisitante = null) =>
        $"{local}-{visitante}" + (tbLocal is { } a && tbVisitante is { } b ? $" ({a}-{b})" : "");
}
