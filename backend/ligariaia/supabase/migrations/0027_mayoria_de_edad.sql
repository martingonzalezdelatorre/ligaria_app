-- =====================================================================
-- Mayoría de edad: una sola función, comparando fechas.
--
-- Antes se usaba `age(current_date, nac) >= interval '18 years'`. Postgres compara
-- intervalos contando 1 mes = 30 días, así que el día anterior al 18.º cumpleaños
-- `age()` puede dar «17 años 11 meses 30 días» (= 18 años) y se trataba como mayor
-- de edad un día antes. Se sustituye en 0014, 0024 y 0025.
--
-- Además, anadir_hijo (0013) no aplicaba la regla «solo menores» de 0014:
-- un tutor podía registrar como hijo a un adulto.
-- =====================================================================

-- 18 años cumplidos hoy o antes. Sin fecha de nacimiento, no se considera mayor.
create function app.es_mayor_de_edad(nac date) returns boolean
language sql stable set search_path = public, pg_temp as $$
  select nac is not null and nac <= (current_date - interval '18 years')::date
$$;
grant execute on function app.es_mayor_de_edad(date) to authenticated;

-- 0014: anadir_tutor / crear_jugador_con_tutores
create or replace function app.anadir_tutor_int(
  p_jugador uuid, p_nombre text, p_parentesco text, p_email text, p_telefono text)
returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare
  org uuid := app.org_de_jugador(p_jugador);
  mail text := lower(btrim(coalesce(p_email, '')));
  par text := nullif(btrim(coalesce(p_parentesco, '')), '');
  nac date;
  inv invitacion; uid uuid; rid smallint;
begin
  if org is null then raise exception 'el jugador no pertenece a ninguna organización' using errcode = '23514'; end if;
  select fecha_nacimiento into nac from jugador where id = p_jugador;
  if app.es_mayor_de_edad(nac) then
    raise exception 'el jugador es mayor de edad y no necesita tutor' using errcode = '23514';
  end if;
  if mail !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'el email del tutor no es válido' using errcode = '23514';
  end if;
  select id into rid from rol where codigo = 'TUTOR';
  -- Una misma persona no se asocia dos veces al mismo jugador.
  if exists (select 1 from invitacion where jugador_id = p_jugador and lower(email) = mail
             and rol_id = rid and aplicada_en is null)
     or exists (select 1 from tutor_jugador tj join usuario u on u.id = tj.tutor_usuario_id
                where tj.jugador_id = p_jugador and lower(u.email) = mail) then
    raise exception 'ese tutor ya está asociado al jugador' using errcode = '23505';
  end if;
  insert into invitacion (organizacion_id, email, rol_id, jugador_id, parentesco, nombre_contacto, telefono_contacto)
    values (org, mail, rid, p_jugador, par, left(nullif(btrim(coalesce(p_nombre, '')), ''), 160),
            left(nullif(btrim(coalesce(p_telefono, '')), ''), 40))
    returning * into inv;
  select id into uid from usuario where lower(email) = mail;
  if uid is not null then perform app.aplicar_invitacion(inv, uid); return 'vinculado'; end if;
  return 'pendiente';
end $$;

-- 0013: anadir_hijo ahora solo admite menores
create or replace function public.anadir_hijo(
  p_org uuid, p_nombre text, p_apellidos text, p_fecha_nacimiento date, p_parentesco text default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); jid uuid; nom text := nullif(btrim(p_nombre), '');
        ape text := nullif(btrim(coalesce(p_apellidos, '')), '');
begin
  if uid is null or not app.tiene_rol(p_org, array['TUTOR']) then
    raise exception 'sin permiso: solo los tutores de esta organización pueden añadir hijos' using errcode = '42501';
  end if;
  if nom is null then raise exception 'el nombre es obligatorio' using errcode = '23514'; end if;
  if p_fecha_nacimiento is null or p_fecha_nacimiento > current_date
     or p_fecha_nacimiento < current_date - interval '100 years' then
    raise exception 'fecha de nacimiento no válida' using errcode = '23514';
  end if;
  if app.es_mayor_de_edad(p_fecha_nacimiento) then
    raise exception 'el jugador es mayor de edad y no necesita tutor' using errcode = '23514';
  end if;
  if (select count(*) from tutor_jugador tj join jugador j on j.id = tj.jugador_id
      where tj.tutor_usuario_id = uid and j.organizacion_id = p_org) >= 12 then
    raise exception 'has alcanzado el máximo de hijos que se pueden añadir' using errcode = '23514';
  end if;
  -- Si la escuela ya dio de alta a ese alumno, no se duplica ni se enlaza sin permiso: que lo asocie la escuela.
  if exists (select 1 from jugador where organizacion_id = p_org and lower(btrim(nombre)) = lower(nom)
             and lower(btrim(coalesce(apellidos, ''))) = lower(coalesce(ape, ''))
             and fecha_nacimiento = p_fecha_nacimiento) then
    raise exception 'ese alumno ya está dado de alta: pide a tu escuela que te asocie como tutor' using errcode = '23505';
  end if;
  insert into jugador (organizacion_id, nombre, apellidos, fecha_nacimiento)
    values (p_org, left(nom, 120), left(ape, 120), p_fecha_nacimiento) returning id into jid;
  insert into tutor_jugador (tutor_usuario_id, jugador_id, parentesco)
    values (uid, jid, left(nullif(btrim(coalesce(p_parentesco, '')), ''), 40));
  return jid;
end $$;

-- 0024: editar_hijo y borrar_hijo
create or replace function public.editar_hijo(
  p_jugador uuid, p_nombre text, p_apellidos text, p_fecha_nacimiento date)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare j jugador; nom text := nullif(btrim(p_nombre), '');
        ape text := nullif(btrim(coalesce(p_apellidos, '')), '');
begin
  if not app.es_tutor_de(p_jugador) then
    raise exception 'sin permiso: solo puedes editar las fichas de tus hijos' using errcode = '42501';
  end if;
  select * into j from jugador where id = p_jugador;
  if app.es_mayor_de_edad(j.fecha_nacimiento) then
    raise exception 'el jugador es mayor de edad' using errcode = '23514';
  end if;
  if nom is null then raise exception 'el nombre es obligatorio' using errcode = '23514'; end if;
  if p_fecha_nacimiento is null or p_fecha_nacimiento > current_date
     or app.es_mayor_de_edad(p_fecha_nacimiento) then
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

create or replace function public.borrar_hijo(p_jugador uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not app.es_tutor_de(p_jugador) then
    raise exception 'sin permiso: solo puedes eliminar las fichas de tus hijos' using errcode = '42501';
  end if;
  if exists (select 1 from jugador where id = p_jugador
             and (usuario_id is not null or app.es_mayor_de_edad(fecha_nacimiento)))
     or exists (select 1 from equipo_miembro where jugador_id = p_jugador)
     or exists (select 1 from partido_jugador where jugador_id = p_jugador)
     or exists (select 1 from tutor_jugador where jugador_id = p_jugador and tutor_usuario_id <> auth.uid())
     or exists (select 1 from invitacion where jugador_id = p_jugador and aplicada_en is null) then
    raise exception 'ficha en uso: pide a tu escuela que la elimine' using errcode = '23503';
  end if;
  delete from jugador where id = p_jugador;
end $$;

-- 0025: quién responde a una convocatoria (tutor, o el propio jugador si ya es mayor o no tiene fecha)
create or replace function app.puede_responder(j uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app.es_tutor_de(j) or (app.es_yo(j) and exists (
    select 1 from jugador where id = j
      and (fecha_nacimiento is null or app.es_mayor_de_edad(fecha_nacimiento))))
$$;
