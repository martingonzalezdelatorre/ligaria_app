using System.Text.Json;

namespace IberiaTechnology.LigariaFriends.Services.Application.Amistosos;

public sealed record AmistosoDto(Guid Id, Guid? GrupoId, string Deporte, string LocalNombre, string VisitanteNombre, string Estado,
    int SetsParaGanar, string? Ganador, string? Resultado, DateTimeOffset? FechaHora, string? Lugar, Guid CreadoPor);
public sealed record CrearAmistosoRequest(Guid? GrupoId, string Deporte, List<Guid>? Local, List<Guid>? Visitante, int SetsParaGanar, DateTimeOffset? FechaHora, string? Lugar);

public sealed record ConfirmacionDto(Guid RefId, int Total, int Confirmados, bool YoJuego, bool YoConfirmado, bool Confirmado,
    DateTimeOffset? ConfirmaHasta, int BorradoAutorizado, bool YoAutoriceBorrado);
public sealed record PartidoRefRequest(Guid? AmistosoId, Guid? PartidoId);
public sealed record BorradoDto(bool Borrado);

public sealed record PublicarMarcadorRequest(Guid? AmistosoId, Guid? PartidoId, JsonElement? Estado);
