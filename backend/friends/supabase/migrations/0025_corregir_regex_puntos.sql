-- =====================================================================
-- Corrige guardar_puntos (0021): el patrón '^[LV]{4,800}$' es inválido en PostgreSQL
-- (máximo 255 repeticiones: «invalid regular expression: invalid repetition count(s)»),
-- así que la función y el CHECK de resultado_puntos fallaban siempre y nunca se guardaban
-- los puntos. Se valida con '^[LV]+$' más la longitud (4 a 800 puntos).
-- =====================================================================

alter table public.resultado_puntos drop constraint resultado_puntos_puntos_check;
alter table public.resultado_puntos add constraint resultado_puntos_puntos_check
  check (puntos ~ '^[LV]+$' and char_length(puntos) between 4 and 800);

create or replace function public.guardar_puntos(p_amistoso uuid, p_partido uuid, p_puntos text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := (select auth.uid());
  pl int; pv int;
begin
  if uid is null then raise exception 'Debes iniciar sesión.' using errcode = '28000'; end if;
  if (p_amistoso is null) = (p_partido is null) then
    raise exception 'Indica un partido.' using errcode = '22023';
  end if;
  if p_puntos is null or p_puntos !~ '^[LV]+$' or char_length(p_puntos) not between 4 and 800 then
    raise exception 'Formato de puntos no válido.' using errcode = '22023';
  end if;
  pv := length(p_puntos) - length(replace(p_puntos, 'V', ''));
  pl := length(p_puntos) - pv;

  if p_amistoso is not null then
    if not exists (select 1 from public.amistoso where id = p_amistoso and estado = 'JUGADO') then
      raise exception 'El partido aún no tiene resultado.' using errcode = 'P0001';
    end if;
    if not (exists (select 1 from public.amistoso a
                    where a.id = p_amistoso
                      and (coalesce(app.es_admin_grupo(a.grupo_id), false) or a.creado_por = uid))
            or app.es_jugador_de_amistoso(p_amistoso, uid)) then
      raise exception 'No puedes guardar los puntos de este partido.' using errcode = '42501';
    end if;
    insert into public.resultado_puntos (amistoso_id, puntos, puntos_local, puntos_visitante, registrado_por)
    values (p_amistoso, p_puntos, pl, pv, uid)
    on conflict (amistoso_id) do update
      set puntos = excluded.puntos, puntos_local = excluded.puntos_local,
          puntos_visitante = excluded.puntos_visitante, registrado_por = excluded.registrado_por,
          created_at = now();
  else
    if not exists (select 1 from public.partido where id = p_partido and estado = 'JUGADO') then
      raise exception 'El partido aún no tiene resultado.' using errcode = 'P0001';
    end if;
    if not (app.es_jugador_de_partido(p_partido, uid)
            or exists (select 1 from public.partido pa where pa.id = p_partido
                       and app.puede_gestionar_liga(pa.liga_id))) then
      raise exception 'No puedes guardar los puntos de este partido.' using errcode = '42501';
    end if;
    insert into public.resultado_puntos (partido_id, puntos, puntos_local, puntos_visitante, registrado_por)
    values (p_partido, p_puntos, pl, pv, uid)
    on conflict (partido_id) do update
      set puntos = excluded.puntos, puntos_local = excluded.puntos_local,
          puntos_visitante = excluded.puntos_visitante, registrado_por = excluded.registrado_por,
          created_at = now();
  end if;
end;
$$;
revoke execute on function public.guardar_puntos(uuid, uuid, text) from public, anon;
grant execute on function public.guardar_puntos(uuid, uuid, text) to authenticated;
