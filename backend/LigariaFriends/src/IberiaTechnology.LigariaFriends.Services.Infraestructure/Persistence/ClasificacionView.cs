using Microsoft.EntityFrameworkCore.Migrations;

namespace IberiaTechnology.LigariaFriends.Services.Infraestructure.Persistence;

/// <summary>Vista dbo.clasificacion (3 puntos por victoria, 1 por empate; cuentan las incomparecencias).</summary>
public static class ClasificacionView
{
    public static void Create(MigrationBuilder mb) => mb.Sql("""
        CREATE VIEW dbo.clasificacion AS
        WITH resultados AS (
            SELECT e.local_inscripcion_id AS inscripcion_id, e.id AS encuentro_id, e.puntos_local AS pf, e.puntos_visitante AS pc
            FROM dbo.encuentro e WHERE e.estado IN ('FINALIZADO', 'NO_PRESENTADO')
            UNION ALL
            SELECT e.visitante_inscripcion_id, e.id, e.puntos_visitante, e.puntos_local
            FROM dbo.encuentro e WHERE e.estado IN ('FINALIZADO', 'NO_PRESENTADO')
        )
        SELECT i.categoria_id, i.id AS inscripcion_id, i.equipo_id,
               COUNT(r.encuentro_id) AS pj,
               COALESCE(SUM(CASE WHEN r.pf > r.pc THEN 1 ELSE 0 END), 0) AS pg,
               COALESCE(SUM(CASE WHEN r.pf = r.pc THEN 1 ELSE 0 END), 0) AS pe,
               COALESCE(SUM(CASE WHEN r.pf < r.pc THEN 1 ELSE 0 END), 0) AS pp,
               COALESCE(SUM(CAST(r.pf AS int)), 0) AS favor,
               COALESCE(SUM(CAST(r.pc AS int)), 0) AS contra,
               COALESCE(SUM(CASE WHEN r.pf > r.pc THEN 3 WHEN r.pf = r.pc THEN 1 ELSE 0 END), 0) AS puntos
        FROM dbo.inscripcion i
        LEFT JOIN resultados r ON r.inscripcion_id = i.id
        WHERE i.estado = 'ACEPTADA'
        GROUP BY i.categoria_id, i.id, i.equipo_id
        """);

    public static void Drop(MigrationBuilder mb) => mb.Sql("DROP VIEW dbo.clasificacion");
}
