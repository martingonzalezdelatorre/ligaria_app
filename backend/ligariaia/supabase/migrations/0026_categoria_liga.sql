-- =====================================================================
-- Categoría de edad de las ligas: solo se inscriben equipos de esa categoría.
-- · competicion.categoria_equipo: mismos códigos que equipo.categoria.
--   Null en las ligas ya existentes (sin restricción).
-- · No confundir con la tabla categoria (divisiones internas de una liga).
-- Requisito: las migraciones se aplican en orden.
-- =====================================================================
alter table public.competicion
  add column categoria_equipo text
  check (categoria_equipo is null or categoria_equipo in
    ('BENJAMIN', 'ALEVIN', 'INFANTIL', 'CADETE', 'JUNIOR', 'ABSOLUTO', 'VETERANOS'));

create function app.check_categoria_inscripcion()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if exists (
    select 1 from categoria ca
      join competicion c on c.id = ca.competicion_id
      join equipo e on e.id = new.equipo_id
     where ca.id = new.categoria_id
       and c.categoria_equipo is not null
       and e.categoria is distinct from c.categoria_equipo
  ) then
    raise exception 'la categoría del equipo no coincide con la de la liga' using errcode = '23514';
  end if;
  return new;
end $$;

create trigger inscripcion_categoria_equipo
  before insert or update of categoria_id, equipo_id on public.inscripcion
  for each row execute function app.check_categoria_inscripcion();

-- Cambiar la categoría de una liga no puede dejar dentro equipos de otra.
create function app.check_categoria_competicion()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.categoria_equipo is not null and exists (
    select 1 from categoria ca
      join inscripcion i on i.categoria_id = ca.id
      join equipo e on e.id = i.equipo_id
     where ca.competicion_id = new.id and e.categoria is distinct from new.categoria_equipo
  ) then
    raise exception 'la categoría del equipo no coincide con la de la liga' using errcode = '23514';
  end if;
  return new;
end $$;

create trigger competicion_categoria_equipo
  before update of categoria_equipo on public.competicion
  for each row execute function app.check_categoria_competicion();

create or replace view public.v_ligas as
  select c.id, c.nombre,
         case c.estado when 'INSCRIPCION_ABIERTA' then 'publicada' else lower(c.estado::text) end as estado,
         c.organizacion_id, c.deporte::text as deporte_id,
         case c.deporte when 'TENIS' then 'Tenis' else 'Pádel' end as deporte,
         c.tipo::text as tipo, c.fecha_inicio, c.fecha_fin, c.created_at,
         c.visibilidad::text as visibilidad,
         c.puntos_victoria::int as puntos_victoria, c.puntos_empate::int as puntos_empate,
         c.puntos_derrota::int as puntos_derrota,
         c.formato::text as formato,
         c.desempate,
         c.juegos_por_set::int as juegos_por_set, c.sets_por_partido::int as sets_por_partido,
         c.super_tiebreak,
         c.categoria_equipo
  from competicion c
  where app.ve_competicion(c.id);

create or replace view public.v_ligas_abiertas as
  select c.id as competicion_id, c.nombre, c.deporte::text as deporte_id,
         case c.deporte when 'TENIS' then 'Tenis' else 'Pádel' end as deporte,
         o.nombre as organizadora,
         c.visibilidad::text as visibilidad,
         c.categoria_equipo
  from competicion c
  join organizacion o on o.id = c.organizacion_id
  where c.estado = 'INSCRIPCION_ABIERTA'
    and ((c.tipo in ('MUNICIPAL', 'ENTRE_ESCUELAS') and (c.visibilidad = 'PUBLICA' or app.invitada_a(c.id)))
         or app.es_miembro(c.organizacion_id) or app.es_admin())
    and (app.es_admin() or exists (select 1 from asignacion_rol ar join rol r on r.id = ar.rol_id
                                   where ar.usuario_id = auth.uid() and r.codigo = 'ADMIN_ESCUELAS'));
