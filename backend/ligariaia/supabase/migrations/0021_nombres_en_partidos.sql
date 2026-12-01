-- =====================================================================
-- En los partidos los jugadores aparecen siempre como nombre e inicial del apellido, sea quien sea
-- quien los consulte. El apellido completo sigue en las fichas, las plantillas y la gestión.
-- Requisito: las migraciones se aplican en orden.
-- =====================================================================
create or replace view public.v_jugadores_competicion as
  select pj.partido_id, ca.competicion_id, lower(pj.lado::text) as lado, j.id as jugador_id,
         trim(j.nombre || ' ' || coalesce(upper(left(nullif(btrim(j.apellidos), ''), 1)) || '.', ''))
           as nombre_mostrado
  from partido_jugador pj
  join partido p on p.id = pj.partido_id
  join encuentro en on en.id = p.encuentro_id
  join jornada jo on jo.id = en.jornada_id
  join categoria ca on ca.id = jo.categoria_id
  join jugador j on j.id = pj.jugador_id
  where app.ve_competicion(ca.competicion_id);
