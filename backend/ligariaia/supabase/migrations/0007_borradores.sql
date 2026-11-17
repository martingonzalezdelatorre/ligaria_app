-- Ligaria · 0007 · Borradores de inscripción (guardados en servidor, cifrados, con caducidad)
--
-- Las llama SOLO la Edge Function `borrador-inscripcion` (service_role), que cifra el borrador entero con
-- AES-256-GCM antes de guardarlo. Un borrador por usuario, escuela y alumno (jugador_id nulo = alumno nuevo).
-- Nunca se guardan en localStorage/sessionStorage. Caducan según config_escuela.borrador_dias (30 por defecto).

create unique index uq_borrador_usuario_org_jugador
  on public.borrador_inscripcion (usuario_id, organizacion_id, coalesce(jugador_id, '00000000-0000-0000-0000-000000000000'::uuid));

-- ¿Puede el usuario rellenar inscripciones en la escuela? Administración o tutor de la organización.
create function app.usuario_inscribe_en(u uuid, org uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select app.usuario_admin_org(u, org) or exists (
    select 1 from asignacion_rol ar join rol r on r.id = ar.rol_id
    where ar.usuario_id = u and ar.organizacion_id = org and r.codigo = 'TUTOR')
$$;
revoke execute on function app.usuario_inscribe_en(uuid, uuid) from public, anon, authenticated;

create function public.guardar_borrador_servidor(
  p_usuario uuid, p_org uuid, p_jugador uuid, p_payload_b64 text, p_key_version smallint, p_paso smallint)
returns timestamptz language plpgsql security definer set search_path = public, pg_temp as $$
declare v_exp timestamptz := app.expira_borrador(p_org);
begin
  if not app.usuario_inscribe_en(p_usuario, p_org)
     or (p_jugador is not null and not (exists (select 1 from jugador where id = p_jugador and organizacion_id = p_org)
                                        and app.usuario_puede_alumno(p_usuario, p_jugador))) then
    raise exception 'SIN_PERMISO' using errcode = '42501';
  end if;
  insert into borrador_inscripcion (usuario_id, organizacion_id, jugador_id, payload_cifrado, key_version, paso, expira_en)
    values (p_usuario, p_org, p_jugador, decode(p_payload_b64, 'base64'), p_key_version, p_paso, v_exp)
  on conflict (usuario_id, organizacion_id, coalesce(jugador_id, '00000000-0000-0000-0000-000000000000'::uuid))
  do update set payload_cifrado = excluded.payload_cifrado, key_version = excluded.key_version,
                paso = excluded.paso, expira_en = excluded.expira_en, updated_at = now();
  return v_exp;
end $$;

-- Devuelve null si no hay borrador o ya caducó (en ese caso lo elimina).
create function public.leer_borrador_servidor(p_usuario uuid, p_org uuid, p_jugador uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare b borrador_inscripcion;
begin
  select * into b from borrador_inscripcion
   where usuario_id = p_usuario and organizacion_id = p_org
     and jugador_id is not distinct from p_jugador;
  if not found then return null; end if;
  if b.expira_en < now() then
    delete from borrador_inscripcion where id = b.id;
    return null;
  end if;
  return jsonb_build_object('payload_b64', replace(encode(b.payload_cifrado, 'base64'), E'\n', ''), 'key_version', b.key_version,
                            'paso', b.paso, 'expira_en', b.expira_en);
end $$;

create function public.borrar_borrador_servidor(p_usuario uuid, p_org uuid, p_jugador uuid)
returns void language sql security definer set search_path = public, pg_temp as $$
  delete from borrador_inscripcion
   where usuario_id = p_usuario and organizacion_id = p_org and jugador_id is not distinct from p_jugador
$$;

revoke execute on function public.guardar_borrador_servidor(uuid, uuid, uuid, text, smallint, smallint),
  public.leer_borrador_servidor(uuid, uuid, uuid), public.borrar_borrador_servidor(uuid, uuid, uuid)
  from public, anon, authenticated;
