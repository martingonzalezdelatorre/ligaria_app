-- =====================================================================
-- Privacidad de plantillas: pertenecer a una escuela (p. ej. como padre o madre) ya no basta
-- para leer los nombres de todos sus jugadores.
-- · Plantilla de un equipo: administración y organización de ligas de la escuela, entrenador del
--   equipo, sus jugadores con cuenta y los tutores de sus jugadores.
-- · El entrenador ve además la de los rivales de su misma escuela (la necesita para anotar la
--   alineación al registrar un resultado).
-- · En un partido, quien no cumple lo anterior ve nombre e inicial del apellido.
-- Requisito: las migraciones se aplican en orden.
-- =====================================================================

-- ¿Puedo ver los nombres completos de la plantilla de este equipo?
create function app.ve_plantilla(eq uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app.es_admin()
    or app.gestiona(app.org_de_equipo(eq))
    or app.entrena_equipo(eq)
    or app.participa_en_equipo(eq)
    -- rival de un equipo que entreno, siendo ambos de la escuela a la que pertenezco
    or (app.es_miembro(app.org_de_equipo(eq)) and exists (
      select 1 from encuentro en
      join inscripcion il on il.id = en.local_inscripcion_id
      join inscripcion iv on iv.id = en.visitante_inscripcion_id
      where (il.equipo_id = eq and app.entrena_equipo(iv.equipo_id))
         or (iv.equipo_id = eq and app.entrena_equipo(il.equipo_id))))
$$;

revoke execute on function app.ve_plantilla(uuid) from public;
grant execute on function app.ve_plantilla(uuid) to authenticated;

create or replace view public.v_jugadores_equipo as
  select em.equipo_id, j.id as jugador_id, j.nombre, coalesce(j.apellidos, '') as apellidos
  from equipo_miembro em
  join jugador j on j.id = em.jugador_id
  where app.ve_plantilla(em.equipo_id);

create or replace view public.v_jugadores_competicion as
  select pj.partido_id, ca.competicion_id, lower(pj.lado::text) as lado, j.id as jugador_id,
         case when app.es_admin() or (j.organizacion_id is not null and app.gestiona(j.organizacion_id))
                   or app.es_yo(j.id) or app.es_tutor_de(j.id)
                   or exists (select 1 from equipo_miembro em
                              where em.jugador_id = j.id and app.ve_plantilla(em.equipo_id))
              then trim(j.nombre || ' ' || coalesce(j.apellidos, ''))
              else trim(j.nombre || ' ' || coalesce(upper(left(nullif(j.apellidos, ''), 1)) || '.', ''))
         end as nombre_mostrado
  from partido_jugador pj
  join partido p on p.id = pj.partido_id
  join encuentro en on en.id = p.encuentro_id
  join jornada jo on jo.id = en.jornada_id
  join categoria ca on ca.id = jo.categoria_id
  join jugador j on j.id = pj.jugador_id
  where app.ve_competicion(ca.competicion_id);
