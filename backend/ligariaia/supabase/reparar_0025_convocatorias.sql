-- =====================================================================
-- REPARACIÓN de la 0025 para una base de datos donde ya existe app.puede_responder (la redefinió la 0027)
-- pero falta la tabla public.convocatoria: la 0025 original falla con «function puede_responder already exists».
-- Es la 0025 sin esa función (se conserva la versión de la 0027) y repetible sin errores.
-- Después de ejecutarla, aplica la 0028.
-- =====================================================================
-- =====================================================================
-- Convocatorias de partido.
-- · La familia (o el jugador adulto) apunta a su hijo a un partido de su equipo, o dice que no puede.
-- · El entrenador ve las respuestas y marca a los convocados; la familia confirma o rechaza.
-- · A un menor solo le responde su madre, padre o tutor.
-- · Si cambia la fecha del partido, las respuestas se borran: hay que volver a confirmar.
-- Requisito: las migraciones se aplican en orden.
-- =====================================================================
create table if not exists public.convocatoria (
  encuentro_id   uuid not null references public.encuentro (id) on delete cascade,
  jugador_id     uuid not null references public.jugador (id) on delete cascade,
  equipo_id      uuid not null references public.equipo (id) on delete cascade,
  convocado      boolean not null default false,
  asiste         boolean,                       -- null: sin responder
  respondido_por uuid references public.usuario (id) on delete set null,
  respondido_at  timestamptz,
  primary key (encuentro_id, jugador_id)
);
-- Sin acceso directo: se lee por la vista y se escribe con las funciones.
alter table public.convocatoria enable row level security;
revoke all on public.convocatoria from anon, authenticated;

-- ¿Juega este equipo un partido que aún admite convocatoria?
create or replace function app.partido_abierto(p_encuentro uuid, p_equipo uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from encuentro en
    join inscripcion i on i.id in (en.local_inscripcion_id, en.visitante_inscripcion_id)
    where en.id = p_encuentro and i.equipo_id = p_equipo
      and en.estado in ('PROGRAMADO', 'APLAZADO')
      and (en.fecha_hora is null or en.fecha_hora > now()))
$$;
revoke execute on function app.partido_abierto(uuid, uuid) from public;
grant execute on function app.partido_abierto(uuid, uuid) to authenticated;

create or replace view public.v_convocatorias as
  select en.id as encuentro_id, eq.id as equipo_id, eq.nombre as equipo, j.id as jugador_id,
         trim(j.nombre || ' ' || coalesce(upper(left(nullif(btrim(j.apellidos), ''), 1)) || '.', ''))
           as nombre_mostrado,
         coalesce(c.convocado, false) as convocado, c.asiste,
         (app.es_yo(j.id) or app.es_tutor_de(j.id)) as es_mio,
         app.puede_responder(j.id) as puede_responder,
         app.gestiona_entrenos(eq.id) as gestiona
  from encuentro en
  join inscripcion i on i.id in (en.local_inscripcion_id, en.visitante_inscripcion_id)
  join equipo eq on eq.id = i.equipo_id
  join equipo_miembro em on em.equipo_id = eq.id
  join jugador j on j.id = em.jugador_id
  left join convocatoria c on c.encuentro_id = en.id and c.jugador_id = j.id and c.equipo_id = eq.id
  where en.estado in ('PROGRAMADO', 'APLAZADO')
    and (en.fecha_hora is null or en.fecha_hora > now())
    and (app.gestiona_entrenos(eq.id) or app.es_yo(j.id) or app.es_tutor_de(j.id));
revoke all on public.v_convocatorias from anon;
grant select on public.v_convocatorias to authenticated;

-- «Alevín A - Rival (12/03/2026 a las 18:00)», para los avisos.
create or replace function app.texto_partido(p_encuentro uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select ql.nombre || ' - ' || qv.nombre || coalesce(
           ' (' || to_char(en.fecha_hora at time zone 'Europe/Madrid', 'DD/MM/YYYY "a las" HH24:MI') || ')', '')
  from encuentro en
  join inscripcion il on il.id = en.local_inscripcion_id join equipo ql on ql.id = il.equipo_id
  join inscripcion iv on iv.id = en.visitante_inscripcion_id join equipo qv on qv.id = iv.equipo_id
  where en.id = p_encuentro
$$;
revoke execute on function app.texto_partido(uuid) from public;

create or replace function public.responder_convocatoria(p_encuentro uuid, p_jugador uuid, p_asiste boolean)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare eq uuid; antes boolean; nom text; u uuid;
begin
  if p_asiste is null then raise exception 'respuesta no válida' using errcode = '23514'; end if;
  if not app.puede_responder(p_jugador) then
    raise exception 'sin permiso: responde la madre, el padre o el tutor' using errcode = '42501';
  end if;
  select em.equipo_id into eq from equipo_miembro em
   where em.jugador_id = p_jugador and app.partido_abierto(p_encuentro, em.equipo_id) limit 1;
  if eq is null then raise exception 'este partido ya no admite respuestas' using errcode = '23514'; end if;
  select asiste into antes from convocatoria where encuentro_id = p_encuentro and jugador_id = p_jugador;
  insert into convocatoria (encuentro_id, jugador_id, equipo_id, asiste, respondido_por, respondido_at)
  values (p_encuentro, p_jugador, eq, p_asiste, auth.uid(), now())
  on conflict (encuentro_id, jugador_id) do update
    set asiste = excluded.asiste, equipo_id = excluded.equipo_id,
        respondido_por = excluded.respondido_por, respondido_at = excluded.respondido_at;
  if antes is distinct from p_asiste then
    select nombre into nom from jugador where id = p_jugador;
    for u in select usuario_id from entrenador_equipo where equipo_id = eq loop
      perform app.notificar(u, 'convocatoria',
        case when p_asiste then nom || ' asistirá' else nom || ' no puede asistir' end,
        app.texto_partido(p_encuentro),
        jsonb_build_object('ruta', 'encuentro', 'encuentro_id', p_encuentro), auth.uid());
    end loop;
  end if;
end $$;

-- Fija la lista de convocados de un equipo (los que no estén en ella dejan de estarlo).
create or replace function public.convocar(p_encuentro uuid, p_equipo uuid, p_jugadores uuid[])
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j uuid; u uuid; nuevos uuid[]; lista uuid[] := coalesce(p_jugadores, '{}');
begin
  if not app.gestiona_entrenos(p_equipo) then
    raise exception 'sin permiso para convocar en este equipo' using errcode = '42501';
  end if;
  if not app.partido_abierto(p_encuentro, p_equipo) then
    raise exception 'este partido ya no admite convocatoria' using errcode = '23514';
  end if;
  if exists (select 1 from unnest(lista) x where not exists (
               select 1 from equipo_miembro where equipo_id = p_equipo and jugador_id = x)) then
    raise exception 'algún jugador no es de este equipo' using errcode = '23514';
  end if;
  select coalesce(array_agg(x), '{}') into nuevos from unnest(lista) x
   where not exists (select 1 from convocatoria c
                     where c.encuentro_id = p_encuentro and c.jugador_id = x and c.convocado);
  update convocatoria set convocado = false
   where encuentro_id = p_encuentro and equipo_id = p_equipo and not jugador_id = any(lista);
  insert into convocatoria (encuentro_id, jugador_id, equipo_id, convocado)
  select p_encuentro, x, p_equipo, true from unnest(lista) x
  on conflict (encuentro_id, jugador_id) do update set convocado = true, equipo_id = excluded.equipo_id;
  foreach j in array nuevos loop
    for u in
      select tutor_usuario_id from tutor_jugador where jugador_id = j
      union select usuario_id from jugador where id = j and usuario_id is not null
    loop
      perform app.notificar(u, 'convocatoria',
        (select nombre from jugador where id = j) || ': convocatoria por confirmar',
        app.texto_partido(p_encuentro),
        jsonb_build_object('ruta', 'encuentro', 'encuentro_id', p_encuentro), auth.uid());
    end loop;
  end loop;
end $$;
revoke execute on function public.responder_convocatoria(uuid, uuid, boolean), public.convocar(uuid, uuid, uuid[])
  from public, anon;
grant execute on function public.responder_convocatoria(uuid, uuid, boolean), public.convocar(uuid, uuid, uuid[])
  to authenticated;

create or replace function public.convocatoria_cambio_fecha() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if old.fecha_hora is distinct from new.fecha_hora then
    update convocatoria set asiste = null, respondido_por = null, respondido_at = null
     where encuentro_id = new.id;
  end if;
  return null;
end $$;
revoke execute on function public.convocatoria_cambio_fecha() from public, anon, authenticated;
drop trigger if exists trg_convocatoria_cambio_fecha on public.encuentro;
create trigger trg_convocatoria_cambio_fecha after update of fecha_hora on public.encuentro
  for each row execute function public.convocatoria_cambio_fecha();
