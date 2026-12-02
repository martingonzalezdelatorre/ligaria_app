-- =====================================================================
-- Ligaria Friends - Partidos registrados: borrado autorizado y confirmación automática.
--
-- 1) Un partido con resultado registrado (amistoso o partido de liga con estado JUGADO) ya no se
--    puede borrar directamente (ni el creador, ni un admin): solo cuando TODOS sus jugadores, de
--    los dos equipos, lo autorizan con autorizar_borrado(). El último en autorizar dispara el borrado.
--    Cambiar el resultado anula las autorizaciones dadas. Quedan fuera de la regla:
--      · los partidos sin resultado (se borran como siempre),
--      · el borrado en cascada al eliminar el grupo entero (solo su creador, 0028),
--      · las operaciones sin usuario (service_role / mantenimiento).
--    Una liga con partidos registrados tampoco se puede borrar sola (arrastraría esos partidos).
-- 2) Si algún jugador no confirma el resultado en 24 horas desde que se registró, el resultado
--    queda confirmado automáticamente (cuenta en rankings y estadísticas). Se evalúa al consultar,
--    sin tareas programadas. Registrar un resultado distinto reinicia las 24 horas.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Momento en que se registró el resultado
-- ---------------------------------------------------------------------
alter table public.amistoso add column resultado_at timestamptz;
alter table public.partido  add column resultado_at timestamptz;

-- Los resultados ya existentes cuentan desde su última modificación (sin disparar triggers).
alter table public.amistoso disable trigger user;
update public.amistoso set resultado_at = updated_at where estado = 'JUGADO';
alter table public.amistoso enable trigger user;
alter table public.partido disable trigger user;
update public.partido set resultado_at = updated_at where estado = 'JUGADO';
alter table public.partido enable trigger user;

create function public.amistoso_fijar_resultado_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.estado <> 'JUGADO' then
    new.resultado_at := null;
  elsif old.estado is distinct from 'JUGADO' or new.ganador is distinct from old.ganador
        or new.sets is distinct from old.sets then
    new.resultado_at := now();
  end if;
  return new;
end;
$$;
create trigger trg_amistoso_resultado_at before update on public.amistoso
  for each row execute function public.amistoso_fijar_resultado_at();

create function public.partido_fijar_resultado_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.estado <> 'JUGADO' then
    new.resultado_at := null;
  elsif old.estado is distinct from 'JUGADO' or new.ganador is distinct from old.ganador then
    new.resultado_at := now();
  end if;
  return new;
end;
$$;
create trigger trg_partido_resultado_at before update on public.partido
  for each row execute function public.partido_fijar_resultado_at();

revoke execute on function public.amistoso_fijar_resultado_at(), public.partido_fijar_resultado_at()
  from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 2. Confirmación automática a las 24 horas
-- ---------------------------------------------------------------------
create function app.plazo_confirmacion() returns interval
language sql immutable set search_path = '' as $$ select interval '24 hours' $$;
grant execute on function app.plazo_confirmacion() to authenticated;

-- Confirmado = lo confirmaron todos los jugadores o pasó el plazo desde que se registró.
-- (create or replace conserva los permisos: solo las usan funciones security definer.)
create or replace function app.amistoso_confirmado(p_amistoso uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select count(*) from public.amistoso_jugador j where j.amistoso_id = p_amistoso), 0) > 0
     and ((select count(*) from public.resultado_confirmacion c where c.amistoso_id = p_amistoso)
          >= (select count(*) from public.amistoso_jugador j where j.amistoso_id = p_amistoso)
          or exists (select 1 from public.amistoso a
                     where a.id = p_amistoso and a.estado = 'JUGADO' and a.resultado_at is not null
                       and a.resultado_at + app.plazo_confirmacion() <= now()))
$$;

create or replace function app.partido_confirmado(p_partido uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select (select count(*) from public.participante_jugador pj
           join public.partido p on pj.participante_id in (p.local_id, p.visitante_id)
          where p.id = p_partido) > 0
     and ((select count(*) from public.resultado_confirmacion c where c.partido_id = p_partido)
          >= (select count(*) from public.participante_jugador pj
               join public.partido p on pj.participante_id in (p.local_id, p.visitante_id)
              where p.id = p_partido)
          or exists (select 1 from public.partido p
                     where p.id = p_partido and p.estado = 'JUGADO' and p.resultado_at is not null
                       and p.resultado_at + app.plazo_confirmacion() <= now()))
$$;

-- Vista de confirmaciones: columnas nuevas `confirmado` (incluye la automática) y `confirma_hasta`.
create or replace view public.v_confirmaciones with (security_invoker = true) as
select a.id as ref_id, a.grupo_id,
       (select count(*) from public.amistoso_jugador j where j.amistoso_id = a.id) as total,
       (select count(*) from public.resultado_confirmacion c where c.amistoso_id = a.id) as confirmados,
       exists (select 1 from public.amistoso_jugador j
               where j.amistoso_id = a.id and j.usuario_id = (select auth.uid())) as yo_juego,
       exists (select 1 from public.resultado_confirmacion c
               where c.amistoso_id = a.id and c.usuario_id = (select auth.uid())) as yo_confirmado,
       (((select count(*) from public.amistoso_jugador j where j.amistoso_id = a.id) > 0
         and (select count(*) from public.resultado_confirmacion c where c.amistoso_id = a.id)
             >= (select count(*) from public.amistoso_jugador j where j.amistoso_id = a.id))
        or coalesce(a.resultado_at + app.plazo_confirmacion() <= now(), false)) as confirmado,
       a.resultado_at + app.plazo_confirmacion() as confirma_hasta
from public.amistoso a where a.estado = 'JUGADO'
union all
select p.id, l.grupo_id,
       (select count(*) from public.participante_jugador pj
         where pj.participante_id in (p.local_id, p.visitante_id)) as total,
       (select count(*) from public.resultado_confirmacion c where c.partido_id = p.id) as confirmados,
       exists (select 1 from public.participante_jugador pj
               where pj.participante_id in (p.local_id, p.visitante_id)
                 and pj.usuario_id = (select auth.uid())) as yo_juego,
       exists (select 1 from public.resultado_confirmacion c
               where c.partido_id = p.id and c.usuario_id = (select auth.uid())) as yo_confirmado,
       (((select count(*) from public.participante_jugador pj
           where pj.participante_id in (p.local_id, p.visitante_id)) > 0
         and (select count(*) from public.resultado_confirmacion c where c.partido_id = p.id)
             >= (select count(*) from public.participante_jugador pj
                  where pj.participante_id in (p.local_id, p.visitante_id)))
        or coalesce(p.resultado_at + app.plazo_confirmacion() <= now(), false)) as confirmado,
       p.resultado_at + app.plazo_confirmacion() as confirma_hasta
from public.partido p join public.liga l on l.id = p.liga_id
where p.estado = 'JUGADO';
grant select on public.v_confirmaciones to authenticated;

-- ---------------------------------------------------------------------
-- 3. Autorizaciones de borrado
-- ---------------------------------------------------------------------
create table public.borrado_autorizacion (
  id           uuid primary key default gen_random_uuid(),
  amistoso_id  uuid references public.amistoso (id) on delete cascade,
  partido_id   uuid references public.partido (id) on delete cascade,
  usuario_id   uuid not null references public.perfil (id) on delete cascade,
  created_at   timestamptz not null default now(),
  check ((amistoso_id is null) <> (partido_id is null)),
  unique (amistoso_id, usuario_id),
  unique (partido_id, usuario_id)
);
create index idx_borrado_aut_usuario on public.borrado_autorizacion (usuario_id);
create index idx_borrado_aut_partido on public.borrado_autorizacion (partido_id);

alter table public.borrado_autorizacion enable row level security;
-- Cada jugador del partido ve quién ha autorizado ya el borrado.
create policy borrado_aut_sel on public.borrado_autorizacion for select to authenticated
  using ((amistoso_id is not null and app.es_jugador_de_amistoso(amistoso_id, (select auth.uid())))
         or (partido_id is not null and app.es_jugador_de_partido(partido_id, (select auth.uid()))));
grant select on public.borrado_autorizacion to authenticated;

-- Autoriza el borrado de un partido con resultado. Devuelve true si con esta autorización ya
-- lo han dado todos los jugadores y el partido se ha borrado; false si faltan autorizaciones.
create function public.autorizar_borrado(p_amistoso uuid, p_partido uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  total int; dadas int;
begin
  if uid is null then raise exception 'Debes iniciar sesión.' using errcode = '28000'; end if;
  if (p_amistoso is null) = (p_partido is null) then
    raise exception 'Indica un partido.' using errcode = '22023';
  end if;

  if p_amistoso is not null then
    if not exists (select 1 from public.amistoso where id = p_amistoso) then
      raise exception 'Partido no encontrado.' using errcode = 'P0002';
    end if;
    if not app.es_jugador_de_amistoso(p_amistoso, uid) then
      raise exception 'Solo los jugadores del partido pueden autorizar su borrado.' using errcode = '42501';
    end if;
    if not exists (select 1 from public.amistoso where id = p_amistoso and estado = 'JUGADO') then
      raise exception 'El partido no tiene resultado: no necesita autorización para borrarse.' using errcode = 'P0001';
    end if;
    insert into public.borrado_autorizacion (amistoso_id, usuario_id) values (p_amistoso, uid)
      on conflict do nothing;
    select count(*) into total from public.amistoso_jugador where amistoso_id = p_amistoso;
    select count(*) into dadas from public.borrado_autorizacion where amistoso_id = p_amistoso;
    if dadas >= total then
      perform set_config('app.borrado_autorizado', 'on', true);
      delete from public.amistoso where id = p_amistoso;
      perform set_config('app.borrado_autorizado', 'off', true);
      return true;
    end if;
  else
    if not exists (select 1 from public.partido where id = p_partido) then
      raise exception 'Partido no encontrado.' using errcode = 'P0002';
    end if;
    if not app.es_jugador_de_partido(p_partido, uid) then
      raise exception 'Solo los jugadores del partido pueden autorizar su borrado.' using errcode = '42501';
    end if;
    if not exists (select 1 from public.partido where id = p_partido and estado = 'JUGADO') then
      raise exception 'El partido no tiene resultado: no necesita autorización para borrarse.' using errcode = 'P0001';
    end if;
    insert into public.borrado_autorizacion (partido_id, usuario_id) values (p_partido, uid)
      on conflict do nothing;
    select count(*) into total
      from public.participante_jugador pj join public.partido pa on pj.participante_id in (pa.local_id, pa.visitante_id)
      where pa.id = p_partido;
    select count(*) into dadas from public.borrado_autorizacion where partido_id = p_partido;
    if dadas >= total then
      perform set_config('app.borrado_autorizado', 'on', true);
      delete from public.partido where id = p_partido;
      perform set_config('app.borrado_autorizado', 'off', true);
      return true;
    end if;
  end if;
  return false;
end;
$$;
revoke execute on function public.autorizar_borrado(uuid, uuid) from public, anon;
grant execute on function public.autorizar_borrado(uuid, uuid) to authenticated;

-- Retira la autorización propia (mientras el partido siga sin borrarse).
create function public.retirar_autorizacion_borrado(p_amistoso uuid, p_partido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception 'Debes iniciar sesión.' using errcode = '28000'; end if;
  if (p_amistoso is null) = (p_partido is null) then
    raise exception 'Indica un partido.' using errcode = '22023';
  end if;
  delete from public.borrado_autorizacion
   where usuario_id = uid and amistoso_id is not distinct from p_amistoso
     and partido_id is not distinct from p_partido;
end;
$$;
revoke execute on function public.retirar_autorizacion_borrado(uuid, uuid) from public, anon;
grant execute on function public.retirar_autorizacion_borrado(uuid, uuid) to authenticated;

-- Si el resultado cambia, las autorizaciones de borrado dadas dejan de valer.
create function public.autorizaciones_obsoletas() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'amistoso' then
    if new.sets is distinct from old.sets or new.ganador is distinct from old.ganador
       or new.estado is distinct from old.estado then
      delete from public.borrado_autorizacion where amistoso_id = new.id;
    end if;
  elsif new.ganador is distinct from old.ganador or new.estado is distinct from old.estado then
    delete from public.borrado_autorizacion where partido_id = new.id;
  end if;
  return null;
end;
$$;
create trigger trg_amistoso_autorizaciones after update on public.amistoso
  for each row execute function public.autorizaciones_obsoletas();
create trigger trg_partido_autorizaciones after update on public.partido
  for each row execute function public.autorizaciones_obsoletas();
revoke execute on function public.autorizaciones_obsoletas() from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 4. Protección contra el borrado directo
-- ---------------------------------------------------------------------
create function public.proteger_borrado_partido() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.estado <> 'JUGADO' then return old; end if;                     -- sin resultado: libre
  if (select auth.uid()) is null then return old; end if;                -- mantenimiento / service_role
  if coalesce(current_setting('app.borrado_autorizado', true), '') = 'on' then return old; end if;
  -- Cascada al borrar el grupo (solo su creador) o la liga (ya comprobado en su propio trigger).
  if tg_table_name = 'amistoso' then
    if old.grupo_id is not null and not exists (select 1 from public.grupo g where g.id = old.grupo_id) then
      return old;
    end if;
  elsif not exists (select 1 from public.liga l where l.id = old.liga_id) then
    return old;
  end if;
  raise exception 'Un partido con resultado solo se borra con la autorización de todos sus jugadores (autorizar_borrado).'
    using errcode = 'P0001';
end;
$$;
create trigger trg_amistoso_proteger_borrado before delete on public.amistoso
  for each row execute function public.proteger_borrado_partido();
create trigger trg_partido_proteger_borrado before delete on public.partido
  for each row execute function public.proteger_borrado_partido();

create function public.proteger_borrado_liga() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then return old; end if;
  if not exists (select 1 from public.grupo g where g.id = old.grupo_id) then return old; end if;  -- cascada del grupo
  if exists (select 1 from public.partido p where p.liga_id = old.id and p.estado = 'JUGADO') then
    raise exception 'La liga tiene partidos con resultado: solo se pueden borrar con la autorización de todos sus jugadores.'
      using errcode = 'P0001';
  end if;
  return old;
end;
$$;
create trigger trg_liga_proteger_borrado before delete on public.liga
  for each row execute function public.proteger_borrado_liga();

revoke execute on function public.proteger_borrado_partido(), public.proteger_borrado_liga()
  from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 5. El reloj de confirmación no es manipulable
-- partido tenía UPDATE de tabla completa: un jugador o admin habría podido escribir resultado_at
-- (adelantar la confirmación automática). Se limita el UPDATE a las columnas que la app edita;
-- resultado_at, id, created_at y updated_at solo los fijan los triggers.
-- ---------------------------------------------------------------------
revoke update on public.partido from authenticated;
grant update (liga_id, ronda, local_id, visitante_id, fecha_hora, lugar, estado, ganador)
  on public.partido to authenticated;
