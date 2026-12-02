-- 0004 · Robustez de datos y de altas (hallazgos H4–H12 de INFORME_PRUEBAS_ROLES.md).

-- ───────── H4 · Campos estructurales de la competición ─────────
-- Quien organiza una liga no puede moverla a otra organización ni traspasarla (organizacion_id, organizador_id),
-- ni cambiar deporte o tipo una vez publicada o con equipos inscritos. El ADMINISTRADOR y las herramientas internas
-- (sin sesión: seed, soporte) quedan exentos; las RPC (generar_calendario, registrar_resultado…) solo tocan `estado`.
create function app.proteger_competicion() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or app.es_admin() then return new; end if;
  if new.organizacion_id is distinct from old.organizacion_id or new.organizador_id is distinct from old.organizador_id then
    raise exception 'no se puede cambiar la organización ni el organizador de la competición' using errcode = '42501';
  end if;
  if (new.deporte is distinct from old.deporte or new.tipo is distinct from old.tipo)
     and (old.estado <> 'BORRADOR'
          or exists (select 1 from categoria ca join inscripcion i on i.categoria_id = ca.id where ca.competicion_id = old.id)) then
    raise exception 'el deporte y el tipo no se pueden cambiar con la competición publicada o con equipos inscritos'
      using errcode = '23514';
  end if;
  return new;
end $$;
revoke execute on function app.proteger_competicion() from public;
create trigger comp_proteger before update on public.competicion
  for each row execute function app.proteger_competicion();

-- ───────── H5 · H6 · H7 · Validación del resultado ─────────
-- · Cada partido con sets necesita al menos un jugador asignado (H6; basta el lado del entrenador que registra, porque
--   no puede leer la plantilla del rival) y sin repetidos (H7, antes error técnico de clave duplicada).
-- · Marcadores razonables: 0–30 juegos por set y como mucho 5 sets por partido (H5; el super tie-break 10-8 sigue siendo válido).
create or replace function app.escribir_resultado(p_enc uuid, p_res jsonb) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  e encuentro; part jsonb; pa partido; lado_x text; pid text; st record;
  esperados int; total_sets int := 0; inc text; jl int; jv int; eq uuid; nj int;
  npart int; sl int; sv int; wl int := 0; wv int := 0; nsets int; vistos uuid[]; njp int;
begin
  select * into e from encuentro where id = p_enc for update;
  inc := nullif(p_res ->> 'incomparecencia', '');
  if inc is not null and inc not in ('local', 'visitante') then raise exception 'incomparecencia no válida'; end if;

  delete from set_partido where partido_id in (select id from partido where encuentro_id = p_enc);
  delete from partido_jugador where partido_id in (select id from partido where encuentro_id = p_enc);
  update partido set lado_ganador = null where encuentro_id = p_enc;
  select count(*) into npart from partido where encuentro_id = p_enc;

  if inc is not null then
    update encuentro set estado = 'NO_PRESENTADO',
           puntos_local = case when inc = 'local' then 0 else npart end,
           puntos_visitante = case when inc = 'visitante' then 0 else npart end
      where id = p_enc;
    return;
  end if;

  for part in select value from jsonb_array_elements(coalesce(p_res -> 'partidos', '[]'::jsonb)) loop
    select * into pa from partido where encuentro_id = p_enc and orden = (part ->> 'orden')::int;
    if not found then raise exception 'el partido % no existe en el encuentro', part ->> 'orden'; end if;
    esperados := case pa.tipo when 'DOBLES' then 2 else 1 end;
    nsets := coalesce(jsonb_array_length(part -> 'sets'), 0);
    if nsets > 5 then raise exception 'demasiados sets en el partido %', pa.orden; end if;
    njp := 0;

    foreach lado_x in array array['local', 'visitante'] loop
      select i.equipo_id into eq from inscripcion i
        where i.id = case lado_x when 'local' then e.local_inscripcion_id else e.visitante_inscripcion_id end;
      nj := 0; vistos := array[]::uuid[];
      for pid in select value from jsonb_array_elements_text(coalesce(part -> lado_x, '[]'::jsonb)) loop
        if pid::uuid = any (vistos) then
          raise exception 'jugador repetido en el partido %', pa.orden;
        end if;
        vistos := vistos || pid::uuid;
        nj := nj + 1;
        if not exists (select 1 from equipo_miembro where equipo_id = eq and jugador_id = pid::uuid) then
          raise exception 'el jugador % no pertenece al equipo %', pid, lado_x;
        end if;
        insert into partido_jugador (partido_id, jugador_id, lado) values (pa.id, pid::uuid, upper(lado_x)::lado_tipo);
      end loop;
      if nj > esperados then raise exception 'demasiados jugadores en el partido %', pa.orden; end if;
      njp := njp + nj;
    end loop;
    if njp = 0 and nsets > 0 then raise exception 'faltan los jugadores del partido %', pa.orden; end if;

    sl := 0; sv := 0;
    for st in select value, ordinality as n from jsonb_array_elements(coalesce(part -> 'sets', '[]'::jsonb)) with ordinality loop
      if jsonb_typeof(st.value) <> 'array' or jsonb_array_length(st.value) <> 2 then
        raise exception 'set con formato incorrecto';
      end if;
      jl := (st.value ->> 0)::int; jv := (st.value ->> 1)::int;
      if jl < 0 or jv < 0 or jl = jv or jl > 30 or jv > 30 then raise exception 'marcador de set no válido: %-%', jl, jv; end if;
      insert into set_partido (partido_id, numero, juegos_local, juegos_visitante) values (pa.id, st.n, jl, jv);
      total_sets := total_sets + 1;
      if jl > jv then sl := sl + 1; else sv := sv + 1; end if;
    end loop;
    if sl > sv then update partido set lado_ganador = 'LOCAL' where id = pa.id; wl := wl + 1;
    elsif sv > sl then update partido set lado_ganador = 'VISITANTE' where id = pa.id; wv := wv + 1;
    end if;
  end loop;

  if total_sets = 0 then raise exception 'el resultado no contiene ningún set'; end if;
  update encuentro set estado = 'FINALIZADO', puntos_local = wl, puntos_visitante = wv where id = p_enc;
end $$;

-- ───────── H8 · Borrar un jugador que ya jugó ─────────
-- Antes: error de clave foránea. Ahora un mensaje claro (la FK restrict sigue protegiendo el histórico).
create function app.proteger_jugador_con_partidos() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if exists (select 1 from partido_jugador where jugador_id = old.id) then
    raise exception 'JUGADOR_CON_PARTIDOS: el jugador ya ha jugado partidos y no se puede borrar' using errcode = '23503';
  end if;
  return old;
end $$;
revoke execute on function app.proteger_jugador_con_partidos() from public;
create trigger jugador_proteger before delete on public.jugador
  for each row execute function app.proteger_jugador_con_partidos();

-- ───────── H9 · Invitar tutor/jugador exige la ficha ─────────
create or replace function public.invitar_usuario(
  p_organizacion uuid, p_email text, p_rol text, p_jugador uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare inv invitacion; uid uuid; mail text := lower(btrim(p_email)); rid smallint;
begin
  if not app.admin_org(p_organizacion) then
    raise exception 'sin permiso para invitar' using errcode = '42501';
  end if;
  if p_rol = 'ADMINISTRADOR' then raise exception 'rol no invitable'; end if;
  select id into rid from rol where codigo = p_rol;
  if rid is null then raise exception 'rol desconocido'; end if;
  if p_rol in ('TUTOR', 'JUGADOR') and p_jugador is null then
    raise exception 'falta la ficha del jugador a la que se vincula la invitación';
  end if;
  if p_jugador is not null and app.org_de_jugador(p_jugador) is distinct from p_organizacion then
    raise exception 'el jugador no pertenece a la organización';
  end if;
  insert into invitacion (organizacion_id, email, rol_id, jugador_id)
    values (p_organizacion, mail, rid, p_jugador) returning * into inv;
  select id into uid from usuario where lower(email) = mail;
  if uid is not null then perform app.aplicar_invitacion(inv, uid); end if;
  return inv.id;
end $$;

-- ───────── H10 · Caducidad de invitaciones (30 días) · H12 · «perfil» sin distinguir mayúsculas ─────────
-- Las invitaciones pendientes ya existentes caducan 30 días después de aplicar esta migración.
alter table public.invitacion add column caduca_en timestamptz not null default (now() + interval '30 days');

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  mail text := lower(coalesce(new.email, ''));
  perfil text := lower(nullif(btrim(coalesce(meta ->> 'perfil', '')), ''));
  nombre_usr text := nullif(btrim(coalesce(meta ->> 'nombre', '')), '');
  ent text := nullif(btrim(coalesce(meta ->> 'entidad', meta ->> 'escuela', '')), '');
  inv invitacion; org uuid; tipo_org organizacion_tipo; cod_rol text;
begin
  if perfil is not null and perfil not in ('escuela', 'ayuntamiento', 'organizador') then
    raise exception 'PERFIL_INVALIDO: solo escuelas, ayuntamientos y organizadores se registran en la web; el resto, por invitación'
      using errcode = '23514';
  end if;

  if perfil is null then
    if coalesce(current_setting('app.alta_libre', true), '') <> 'on'
       and not exists (select 1 from invitacion where lower(email) = mail and aplicada_en is null and caduca_en > now()) then
      raise exception 'REGISTRO_SOLO_INVITACION: no hay ninguna invitación vigente para este correo' using errcode = '23514';
    end if;
  else
    tipo_org := case perfil when 'escuela' then 'ESCUELA' when 'ayuntamiento' then 'AYUNTAMIENTO' else 'GRUPO_AMIGOS' end::organizacion_tipo;
    if ent is null and perfil = 'organizador' then
      ent := 'Ligas de ' || coalesce(nombre_usr, split_part(mail, '@', 1));
    end if;
    if ent is null then
      raise exception 'ESCUELA_REQUERIDA: falta el nombre de la entidad' using errcode = '23514';
    end if;
    if exists (select 1 from organizacion where tipo = tipo_org and lower(btrim(nombre)) = lower(ent)) then
      raise exception 'ESCUELA_EXISTE: la entidad ya existe' using errcode = '23505';
    end if;
  end if;

  insert into usuario (id, email, nombre, apellidos)
  values (new.id, mail, left(nombre_usr, 120), left(nullif(trim(meta ->> 'apellidos'), ''), 120));

  for inv in select * from invitacion where lower(email) = mail and aplicada_en is null and caduca_en > now() loop
    perform app.aplicar_invitacion(inv, new.id);
  end loop;

  if perfil is not null then
    insert into organizacion (tipo, nombre) values (tipo_org, left(ent, 160)) returning id into org;
    cod_rol := case perfil when 'escuela' then 'ADMIN_ESCUELAS' else 'ORGANIZADOR_LIGAS' end;
    insert into asignacion_rol (usuario_id, rol_id, organizacion_id)
      select new.id, r.id, org from rol r where r.codigo = cod_rol;
  end if;
  return new;
end;
$$;
