-- =====================================================================
-- Derechos sobre los datos personales (RGPD) y consentimiento del tutor.
-- · consentimiento_tutor: registro de que la madre, padre o tutor autoriza el tratamiento de los
--   datos de un menor de 14 años. La escuela lo ve (v_consentimientos) para cumplir su deber de
--   acreditarlo; no bloquea el juego, es un registro de cumplimiento.
-- · exportar_datos(): copia de los datos (acceso y portabilidad) de una persona o de un jugador.
-- · anonimizar_jugador(): supresión de una ficha (se borra si nunca se usó; si ya consta en
--   equipos o partidos se anonimiza y se conservan los resultados deportivos).
-- · eliminar_mi_cuenta(): el usuario borra su cuenta y sus datos personales.
-- Requisito: las migraciones se aplican en orden (usa convocatoria, de la 0025, y es_mayor_de_edad, de la 0027).
-- =====================================================================

do $$ begin
  if to_regclass('public.convocatoria') is null then
    raise exception 'Falta la migración 0025 (convocatorias). Aplica las migraciones en orden: 0025, 0026, 0027 y después esta 0028.';
  end if;
  if to_regprocedure('app.es_mayor_de_edad(date)') is null then
    raise exception 'Falta la migración 0027 (mayoría de edad). Aplica las migraciones en orden: 0025, 0026, 0027 y después esta 0028.';
  end if;
end $$;

create function app.es_menor_de_14(nac date) returns boolean
language sql stable set search_path = public, pg_temp as $$
  select nac is not null and nac > (current_date - interval '14 years')::date
$$;
grant execute on function app.es_menor_de_14(date) to authenticated;

-- ───────── Consentimiento del tutor ─────────
create table public.consentimiento_tutor (
  jugador_id        uuid primary key references public.jugador (id) on delete cascade,
  tutor_usuario_id  uuid references public.usuario (id) on delete set null,
  otorgado_en       timestamptz not null default now(),
  retirado_en       timestamptz,
  version_texto     text not null default '2026-12'
);
alter table public.consentimiento_tutor enable row level security;
revoke all on public.consentimiento_tutor from anon, authenticated;

create function public.dar_consentimiento(p_jugador uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not app.es_tutor_de(p_jugador) then
    raise exception 'sin permiso: solo la madre, padre o tutor del jugador puede dar el consentimiento'
      using errcode = '42501';
  end if;
  if app.es_mayor_de_edad((select fecha_nacimiento from jugador where id = p_jugador)) then
    raise exception 'el jugador es mayor de edad' using errcode = '23514';
  end if;
  insert into consentimiento_tutor (jugador_id, tutor_usuario_id)
    values (p_jugador, auth.uid())
  on conflict (jugador_id) do update
    set tutor_usuario_id = auth.uid(), otorgado_en = now(), retirado_en = null;
end $$;

create function public.retirar_consentimiento(p_jugador uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not app.es_tutor_de(p_jugador) then
    raise exception 'sin permiso: solo la madre, padre o tutor del jugador puede retirar el consentimiento'
      using errcode = '42501';
  end if;
  update consentimiento_tutor set retirado_en = now()
   where jugador_id = p_jugador and retirado_en is null;
end $$;

-- Estado del consentimiento: lo ve el tutor de cada menor y quien administra su organización.
create view public.v_consentimientos as
  select j.id as jugador_id, j.organizacion_id, j.nombre, j.apellidos, j.fecha_nacimiento,
         app.es_menor_de_14(j.fecha_nacimiento) as requerido,
         case when c.jugador_id is null then 'pendiente'
              when c.retirado_en is not null then 'retirado'
              else 'otorgado' end as estado,
         c.otorgado_en, c.retirado_en
  from jugador j
  left join consentimiento_tutor c on c.jugador_id = j.id
  where j.fecha_nacimiento is not null
    and not app.es_mayor_de_edad(j.fecha_nacimiento)
    and (app.es_tutor_de(j.id) or app.admin_org(j.organizacion_id));
revoke all on public.v_consentimientos from anon;
grant select on public.v_consentimientos to authenticated;

-- ───────── Acceso y portabilidad ─────────
create function app.datos_jugador(p_jugador uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'ficha', to_jsonb(j) - 'usuario_id',
    'organizacion', (select o.nombre from organizacion o where o.id = j.organizacion_id),
    'equipos', coalesce((select jsonb_agg(jsonb_build_object(
        'equipo', e.nombre, 'deporte', e.deporte, 'fecha_alta', em.fecha_alta, 'capitan', em.capitan))
      from equipo_miembro em join equipo e on e.id = em.equipo_id where em.jugador_id = j.id), '[]'::jsonb),
    'partidos_jugados', (select count(*) from partido_jugador pj where pj.jugador_id = j.id),
    'convocatorias', coalesce((select jsonb_agg(jsonb_build_object(
        'encuentro_id', cv.encuentro_id, 'convocado', cv.convocado, 'asiste', cv.asiste,
        'respondido_at', cv.respondido_at))
      from convocatoria cv where cv.jugador_id = j.id), '[]'::jsonb),
    'consentimiento_tutor', (select to_jsonb(c) - 'jugador_id' - 'tutor_usuario_id'
                             from consentimiento_tutor c where c.jugador_id = j.id))
  from jugador j where j.id = p_jugador
$$;
revoke execute on function app.datos_jugador(uuid) from public, anon, authenticated;

-- Sin parámetro: todos los datos de la persona que llama (cuenta, roles, su ficha y la de sus hijos).
-- Con jugador: solo esa ficha (la pide el propio jugador, su tutor o el administrador de su escuela).
create function public.exportar_datos(p_jugador uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); r jsonb;
begin
  if uid is null then raise exception 'sin permiso' using errcode = '42501'; end if;
  if p_jugador is not null then
    if not (app.es_yo(p_jugador) or app.es_tutor_de(p_jugador)
            or app.admin_org(app.org_de_jugador(p_jugador))) then
      raise exception 'sin permiso para exportar los datos de este jugador' using errcode = '42501';
    end if;
    return jsonb_build_object('generado_en', now(), 'jugador', app.datos_jugador(p_jugador));
  end if;
  select jsonb_build_object(
    'generado_en', now(),
    'cuenta', (select jsonb_build_object('email', u.email, 'nombre', u.nombre, 'apellidos', u.apellidos,
                                         'telefono', u.telefono, 'alta', u.created_at)
               from usuario u where u.id = uid),
    'roles', coalesce((select jsonb_agg(jsonb_build_object(
        'rol', r.codigo, 'organizacion', o.nombre, 'desde', ar.created_at))
      from asignacion_rol ar join rol r on r.id = ar.rol_id
      left join organizacion o on o.id = ar.organizacion_id where ar.usuario_id = uid), '[]'::jsonb),
    'mi_ficha', (select app.datos_jugador(j.id) from jugador j where j.usuario_id = uid),
    'hijos', coalesce((select jsonb_agg(app.datos_jugador(tj.jugador_id))
      from tutor_jugador tj where tj.tutor_usuario_id = uid), '[]'::jsonb),
    'preferencias_notificaciones', coalesce((select jsonb_agg(to_jsonb(p) - 'usuario_id')
      from notificacion_preferencia p where p.usuario_id = uid), '[]'::jsonb))
  into r;
  return r;
end $$;

-- ───────── Supresión ─────────
-- Borra la ficha si nunca se usó; si ya consta en equipos o partidos la anonimiza y conserva el
-- resultado deportivo, que pertenece también a los demás participantes.
create function app.suprimir_jugador(p_jugador uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not exists (select 1 from partido_jugador where jugador_id = p_jugador) then
    delete from convocatoria where jugador_id = p_jugador;
    delete from equipo_miembro where jugador_id = p_jugador;
    delete from invitacion where jugador_id = p_jugador and aplicada_en is null;
    delete from jugador where id = p_jugador;  -- cascada: tutor_jugador y consentimiento
  else
    delete from invitacion where jugador_id = p_jugador and aplicada_en is null;
    delete from tutor_jugador where jugador_id = p_jugador;
    delete from consentimiento_tutor where jugador_id = p_jugador;
    update jugador set nombre = 'Jugador eliminado', apellidos = null, fecha_nacimiento = null,
                       genero = null, nivel = null, mano_dominante = null, usuario_id = null
     where id = p_jugador;
  end if;
end $$;
revoke execute on function app.suprimir_jugador(uuid) from public, anon, authenticated;

create function public.anonimizar_jugador(p_jugador uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not (app.es_yo(p_jugador) or app.es_tutor_de(p_jugador)
          or app.admin_org(app.org_de_jugador(p_jugador))) then
    raise exception 'sin permiso para eliminar los datos de este jugador' using errcode = '42501';
  end if;
  perform app.suprimir_jugador(p_jugador);
end $$;

create function public.eliminar_mi_cuenta()
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); mail text; j uuid; org uuid;
begin
  if uid is null then raise exception 'sin permiso' using errcode = '42501'; end if;
  if app.es_admin() then
    raise exception 'la cuenta de administrador de la plataforma no se puede eliminar desde la app'
      using errcode = '23514';
  end if;
  if exists (select 1 from competicion where organizador_id = uid) then
    raise exception 'organizas ligas: transfiérelas o elimínalas antes de borrar tu cuenta'
      using errcode = '23503';
  end if;
  for org in select ar.organizacion_id from asignacion_rol ar join rol r on r.id = ar.rol_id
             where ar.usuario_id = uid and r.codigo = 'ADMIN_ESCUELAS' and ar.organizacion_id is not null loop
    if not exists (select 1 from asignacion_rol ar join rol r on r.id = ar.rol_id
                   where ar.organizacion_id = org and r.codigo = 'ADMIN_ESCUELAS' and ar.usuario_id <> uid) then
      raise exception 'eres el único administrador de tu organización: nombra a otro antes de borrar tu cuenta'
        using errcode = '23503';
    end if;
  end loop;

  select email into mail from usuario where id = uid;
  -- Mi ficha y las de mis hijos: se borran o se anonimizan. Las de hijos con otro tutor se conservan.
  for j in select id from jugador where usuario_id = uid loop perform app.suprimir_jugador(j); end loop;
  for j in select tj.jugador_id from tutor_jugador tj where tj.tutor_usuario_id = uid
           and not exists (select 1 from tutor_jugador x where x.jugador_id = tj.jugador_id and x.tutor_usuario_id <> uid)
  loop perform app.suprimir_jugador(j); end loop;
  delete from invitacion where lower(email) = lower(mail) and aplicada_en is null;
  delete from auth.users where id = uid;  -- cascada: usuario, roles, notificaciones, vínculos de tutor
end $$;

revoke execute on function
  public.dar_consentimiento(uuid), public.retirar_consentimiento(uuid), public.exportar_datos(uuid),
  public.anonimizar_jugador(uuid), public.eliminar_mi_cuenta()
  from public, anon;
grant execute on function
  public.dar_consentimiento(uuid), public.retirar_consentimiento(uuid), public.exportar_datos(uuid),
  public.anonimizar_jugador(uuid), public.eliminar_mi_cuenta()
  to authenticated;
