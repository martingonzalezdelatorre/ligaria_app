-- =====================================================================
-- Ligaria Friends - Avisos del borrado autorizado de partidos (tipo «borrado_partido»).
--  * Cuando un jugador autoriza borrar un partido con resultado, se avisa a los demás jugadores
--    (los rivales y, en dobles, también a su pareja) con cuántas autorizaciones lleva.
--  * Cuando la última autorización borra el partido, se avisa a los demás de que se ha borrado.
-- Respeta las preferencias de cada usuario (app.notificar) y nunca avisa a quien autoriza.
-- Volver a autorizar lo ya autorizado no duplica el aviso.
-- =====================================================================

create or replace function public.autorizar_borrado(p_amistoso uuid, p_partido uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  total int; dadas int;
  jugadores uuid[];
  nuevo boolean;
  quien text;
  j uuid;
  datos jsonb;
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
    with ins as (
      insert into public.borrado_autorizacion (amistoso_id, usuario_id) values (p_amistoso, uid)
      on conflict do nothing returning 1)
    select exists (select 1 from ins) into nuevo;
    select array_agg(usuario_id) into jugadores from public.amistoso_jugador where amistoso_id = p_amistoso;
    select count(*) into dadas from public.borrado_autorizacion where amistoso_id = p_amistoso;
    datos := jsonb_build_object('ruta', 'amistoso', 'amistoso_id', p_amistoso);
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
    with ins as (
      insert into public.borrado_autorizacion (partido_id, usuario_id) values (p_partido, uid)
      on conflict do nothing returning 1)
    select exists (select 1 from ins) into nuevo;
    select array_agg(distinct pj.usuario_id) into jugadores
      from public.participante_jugador pj join public.partido pa on pj.participante_id in (pa.local_id, pa.visitante_id)
      where pa.id = p_partido;
    select count(*) into dadas from public.borrado_autorizacion where partido_id = p_partido;
    datos := jsonb_build_object('ruta', 'partido', 'partido_id', p_partido);
  end if;

  total := coalesce(array_length(jugadores, 1), 0);
  select coalesce(nullif(btrim(apodo), ''), nullif(btrim(nombre), ''), 'Un jugador')
    into quien from public.perfil where id = uid;

  if dadas >= total then
    perform set_config('app.borrado_autorizado', 'on', true);
    if p_amistoso is not null then
      delete from public.amistoso where id = p_amistoso;
    else
      delete from public.partido where id = p_partido;
    end if;
    perform set_config('app.borrado_autorizado', 'off', true);
    foreach j in array coalesce(jugadores, '{}'::uuid[]) loop
      perform app.notificar(j, 'borrado_partido', 'Partido borrado',
        'Se ha borrado un partido con resultado tras la autorización de todos sus jugadores.',
        datos - 'ruta' - 'amistoso_id' - 'partido_id', uid);
    end loop;
    return true;
  end if;

  if nuevo then
    foreach j in array jugadores loop
      perform app.notificar(j, 'borrado_partido', 'Borrado de partido autorizado',
        format('%s ha autorizado borrar un partido con resultado (%s/%s). Entra en el partido para autorizarlo tú también o ignóralo si no estás de acuerdo.',
               quien, dadas, total),
        datos, uid);
    end loop;
  end if;
  return false;
end;
$$;
revoke execute on function public.autorizar_borrado(uuid, uuid) from public, anon;
grant execute on function public.autorizar_borrado(uuid, uuid) to authenticated;
