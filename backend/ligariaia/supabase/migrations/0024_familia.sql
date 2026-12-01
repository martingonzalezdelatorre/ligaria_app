-- =====================================================================
-- Área de familia.
-- · Avisos al crear, cambiar o cancelar un entreno (tipo de notificación 'entreno').
-- · v_mis_jugadores_equipo: en qué equipos juegan mis hijos (y yo), para identificarlos en la app.
-- · editar_hijo / borrar_hijo: el tutor corrige la ficha de un hijo menor, o la elimina si nunca se
--   ha usado. Lo que ya está en un equipo o tiene partidos lo gestiona la escuela.
-- Requisito: las migraciones se aplican en orden.
-- =====================================================================
create function public.notif_entreno() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  r public.entreno;
  v_equipo text; v_titulo text; u uuid;
begin
  if tg_op = 'DELETE' then r := old; else r := new; end if;
  if tg_op = 'UPDATE' and old.equipo_id = new.equipo_id and old.fecha_hora = new.fecha_hora
     and old.duracion_min is not distinct from new.duracion_min
     and old.lugar is not distinct from new.lugar and old.notas is not distinct from new.notas then
    return null;
  end if;
  -- Un entreno ya pasado (se borra o se corrige el historial) no interesa a nadie.
  if r.fecha_hora < now() and (tg_op <> 'UPDATE' or old.fecha_hora < now()) then return null; end if;
  select nombre into v_equipo from public.equipo where id = r.equipo_id;
  if v_equipo is null then return null; end if;  -- se está borrando el equipo entero
  v_titulo := case tg_op when 'INSERT' then 'Nuevo entreno'
                         when 'UPDATE' then 'Entreno modificado' else 'Entreno cancelado' end;
  for u in select app.destinatarios_equipo(r.equipo_id) loop
    perform app.notificar(u, 'entreno', v_titulo,
      format('%s: %s%s.', v_equipo,
             to_char(r.fecha_hora at time zone 'Europe/Madrid', 'DD/MM/YYYY "a las" HH24:MI'),
             coalesce(' · ' || nullif(r.lugar, ''), '')),
      jsonb_build_object('ruta', 'entreno', 'equipo_id', r.equipo_id), uid);
  end loop;
  return null;
end $$;
revoke execute on function public.notif_entreno() from public, anon, authenticated;
create trigger trg_notif_entreno after insert or update or delete on public.entreno
  for each row execute function public.notif_entreno();

create view public.v_mis_jugadores_equipo as
  select em.equipo_id, j.id as jugador_id, j.nombre,
         case when j.usuario_id = auth.uid() then 'propia' else 'tutor' end as relacion
  from equipo_miembro em
  join jugador j on j.id = em.jugador_id
  where j.usuario_id = auth.uid() or app.es_tutor_de(j.id);
revoke all on public.v_mis_jugadores_equipo from anon;
grant select on public.v_mis_jugadores_equipo to authenticated;

create function public.editar_hijo(
  p_jugador uuid, p_nombre text, p_apellidos text, p_fecha_nacimiento date)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j jugador; nom text := nullif(btrim(p_nombre), '');
        ape text := nullif(btrim(coalesce(p_apellidos, '')), '');
begin
  if not app.es_tutor_de(p_jugador) then
    raise exception 'sin permiso: solo puedes editar las fichas de tus hijos' using errcode = '42501';
  end if;
  select * into j from jugador where id = p_jugador;
  if age(current_date, j.fecha_nacimiento) >= interval '18 years' then
    raise exception 'el jugador es mayor de edad' using errcode = '23514';
  end if;
  if nom is null then raise exception 'el nombre es obligatorio' using errcode = '23514'; end if;
  if p_fecha_nacimiento is null or p_fecha_nacimiento > current_date
     or age(current_date, p_fecha_nacimiento) >= interval '18 years' then
    raise exception 'fecha de nacimiento no válida' using errcode = '23514';
  end if;
  -- La fecha decide la categoría: con el jugador ya en un equipo solo la cambia la escuela.
  if j.fecha_nacimiento is not null and j.fecha_nacimiento <> p_fecha_nacimiento
     and exists (select 1 from equipo_miembro where jugador_id = p_jugador) then
    raise exception 'ya está en un equipo: la fecha de nacimiento la cambia la escuela' using errcode = '23514';
  end if;
  if exists (select 1 from jugador x where x.id <> p_jugador and x.organizacion_id = j.organizacion_id
             and lower(btrim(x.nombre)) = lower(nom)
             and lower(btrim(coalesce(x.apellidos, ''))) = lower(coalesce(ape, ''))
             and x.fecha_nacimiento = p_fecha_nacimiento) then
    raise exception 'ese alumno ya está dado de alta' using errcode = '23505';
  end if;
  update jugador set nombre = nom, apellidos = ape, fecha_nacimiento = p_fecha_nacimiento
   where id = p_jugador;
end $$;

create function public.borrar_hijo(p_jugador uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not app.es_tutor_de(p_jugador) then
    raise exception 'sin permiso: solo puedes eliminar las fichas de tus hijos' using errcode = '42501';
  end if;
  if exists (select 1 from jugador where id = p_jugador
             and (usuario_id is not null or age(current_date, fecha_nacimiento) >= interval '18 years'))
     or exists (select 1 from equipo_miembro where jugador_id = p_jugador)
     or exists (select 1 from partido_jugador where jugador_id = p_jugador)
     or exists (select 1 from tutor_jugador where jugador_id = p_jugador and tutor_usuario_id <> auth.uid())
     or exists (select 1 from invitacion where jugador_id = p_jugador and aplicada_en is null) then
    raise exception 'ficha en uso: pide a tu escuela que la elimine' using errcode = '23503';
  end if;
  delete from jugador where id = p_jugador;
end $$;

revoke execute on function public.editar_hijo(uuid, text, text, date), public.borrar_hijo(uuid) from public, anon;
grant execute on function public.editar_hijo(uuid, text, text, date), public.borrar_hijo(uuid) to authenticated;
