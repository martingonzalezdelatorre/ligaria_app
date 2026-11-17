-- Ligaria · 0006 · Guardado transaccional de la inscripción de menores
--
-- public.guardar_inscripcion_servidor(usuario, payload) la invoca SOLO la Edge Function `guardar-inscripcion`
-- (service_role), después de validar el formato y de cifrar salud e IBAN. Recibe los datos sensibles ya
-- cifrados en base64 y nunca ve el texto en claro. Aunque la llamada venga del servidor, la función vuelve a
-- comprobar permisos con el usuario recibido (no se confía en quien llama) y las reglas que protegen la BD:
-- consentimientos obligatorios, 1-2 tutores, firmante principal único, tutor ajeno no enlazable.
-- Los errores llevan solo un código (sin datos personales).

-- ¿Administra el usuario la organización? (equivalente a app.admin_org, pero sin auth.uid())
create function app.usuario_admin_org(u uuid, org uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from asignacion_rol ar join rol r on r.id = ar.rol_id
                 where ar.usuario_id = u and (r.codigo = 'ADMINISTRADOR'
                    or (r.codigo = 'ADMIN_ESCUELAS' and ar.organizacion_id = org)))
$$;

-- ¿Puede el usuario gestionar al alumno? (administración de su escuela o tutor enlazado)
create function app.usuario_puede_alumno(u uuid, j uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from jugador where id = j and app.usuario_admin_org(u, organizacion_id))
      or exists (select 1 from tutor_jugador where jugador_id = j and tutor_usuario_id = u)
      or exists (select 1 from tutor_legal_jugador tj join tutor_legal t on t.id = tj.tutor_id
                 where tj.jugador_id = j and t.usuario_id = u)
$$;

revoke execute on function app.usuario_admin_org(uuid, uuid), app.usuario_puede_alumno(uuid, uuid) from public, anon, authenticated;

create function public.guardar_inscripcion_servidor(p_usuario uuid, p jsonb)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_org     uuid := (p ->> 'organizacion_id')::uuid;
  v_temp    text := p ->> 'temporada';
  v_j       uuid := nullif(p ->> 'jugador_id', '')::uuid;
  v_ie      uuid;
  v_admin   boolean := app.usuario_admin_org(p_usuario, (p ->> 'organizacion_id')::uuid);
  v_nuevo_j boolean := false;
  v_nuevo_i boolean := false;
  v_estado  inscripcion_escuela_estado;
  v_tl      tutor_legal;
  v_tids    uuid[] := '{}';
  v_tid     uuid;
  v_firm    uuid;
  v_actual  int := 0;
  t         jsonb;
  x         jsonb;
  i         int;
  v_pago    jsonb := p -> 'pago';
  v_sal     jsonb := p -> 'salud';
  v_cfg     config_escuela;
  v_tipos   text[];
  v_n       int;
  v_ref     text;
begin
  if v_org is null or v_temp is null or p_usuario is null then raise exception 'PAYLOAD_INVALIDO' using errcode = '22023'; end if;
  if not exists (select 1 from organizacion where id = v_org and tipo = 'ESCUELA') then
    raise exception 'ORGANIZACION_INVALIDA' using errcode = '22023';
  end if;

  -- ── Permisos ──
  if v_j is null then
    if not (v_admin or exists (select 1 from asignacion_rol ar join rol r on r.id = ar.rol_id
                               where ar.usuario_id = p_usuario and ar.organizacion_id = v_org and r.codigo = 'TUTOR')) then
      raise exception 'SIN_PERMISO' using errcode = '42501';
    end if;
  else
    if not exists (select 1 from jugador where id = v_j and organizacion_id = v_org)
       or not app.usuario_puede_alumno(p_usuario, v_j) then
      raise exception 'SIN_PERMISO' using errcode = '42501';
    end if;
  end if;

  -- ── Reglas de la BD: tutores y consentimientos ──
  v_n := coalesce(jsonb_array_length(p -> 'tutores'), 0);
  if v_n < 1 or v_n > 2 then raise exception 'TUTORES_INVALIDOS' using errcode = '23514'; end if;
  if (select count(*) from jsonb_array_elements(p -> 'tutores') e where (e ->> 'es_firmante_principal')::boolean) <> 1 then
    raise exception 'FIRMANTE_INVALIDO' using errcode = '23514';
  end if;

  select * into v_cfg from config_escuela where organizacion_id = v_org;
  select coalesce(array_agg(e ->> 'tipo'), '{}') into v_tipos
    from jsonb_array_elements(coalesce(p -> 'consentimientos', '[]'::jsonb)) e where (e ->> 'aceptado')::boolean;
  if not (v_tipos @> array['TRATAMIENTO_DATOS', 'DATOS_SALUD', 'REGLAMENTO_CONDICIONES'])
     or ((coalesce((p #>> '{alumno,puede_irse_solo}')::boolean, false) or coalesce(jsonb_array_length(p -> 'autorizados'), 0) > 0)
         and not v_tipos @> array['SALIDA_RECOGIDA'])
     or (coalesce(v_cfg.exencion_activa, false) and not v_tipos @> array['EXENCION_RESPONSABILIDAD']) then
    raise exception 'CONSENTIMIENTO_OBLIGATORIO' using errcode = '23514';
  end if;
  -- cada versión de texto debe existir (placeholders versionados definidos por la escuela)
  if exists (select 1 from jsonb_array_elements(coalesce(p -> 'consentimientos', '[]'::jsonb)) e
             where not exists (select 1 from texto_legal_version tv where tv.organizacion_id = v_org
                               and tv.tipo = e ->> 'tipo' and tv.version = (e ->> 'texto_version')::int)) then
    raise exception 'TEXTO_NO_VIGENTE' using errcode = '23514';
  end if;

  -- ── Alumno ──
  if v_j is null then
    insert into jugador (organizacion_id, nombre, apellidos, fecha_nacimiento)
      values (v_org, p #>> '{alumno,nombre}', p #>> '{alumno,apellidos}', (p #>> '{alumno,fecha_nacimiento}')::date)
      returning id into v_j;
    v_nuevo_j := true;
  end if;
  update jugador set nombre = p #>> '{alumno,nombre}', apellidos = p #>> '{alumno,apellidos}',
         fecha_nacimiento = (p #>> '{alumno,fecha_nacimiento}')::date,
         nivel = lower(p #>> '{deportivos,nivel}'),
         mano_dominante = nullif(p #>> '{deportivos,mano_dominante}', '')::mano_tipo
   where id = v_j;
  insert into alumno_ficha (jugador_id, sexo, documento_tipo, documento_numero, nacionalidad, direccion, codigo_postal,
                            localidad, custodia_compartida, puede_irse_solo)
    values (v_j, nullif(p #>> '{alumno,sexo}', ''), nullif(p #>> '{alumno,documento_tipo}', '')::documento_tipo,
            nullif(p #>> '{alumno,documento_numero}', ''), nullif(p #>> '{alumno,nacionalidad}', ''),
            nullif(p #>> '{alumno,direccion}', ''), nullif(p #>> '{alumno,codigo_postal}', ''),
            nullif(p #>> '{alumno,localidad}', ''),
            coalesce((p #>> '{alumno,custodia_compartida}')::boolean, false),
            coalesce((p #>> '{alumno,puede_irse_solo}')::boolean, false))
  on conflict (jugador_id) do update set sexo = excluded.sexo, documento_tipo = excluded.documento_tipo,
    documento_numero = excluded.documento_numero, nacionalidad = excluded.nacionalidad, direccion = excluded.direccion,
    codigo_postal = excluded.codigo_postal, localidad = excluded.localidad,
    custodia_compartida = excluded.custodia_compartida, puede_irse_solo = excluded.puede_irse_solo;

  -- ── Tutores ──
  for i in 0 .. v_n - 1 loop
    t := p -> 'tutores' -> i;
    select * into v_tl from tutor_legal
     where organizacion_id = v_org and upper(documento_numero) = upper(trim(t ->> 'documento_numero'));
    if found then
      -- un tutor ya existente solo se reutiliza si es el propio usuario, la administración o ya es tutor de un
      -- alumno que este usuario gestiona; si no, se evitaría enlazar (y leer) datos de una persona ajena
      if not (v_admin or v_tl.usuario_id = p_usuario or exists (
              select 1 from tutor_legal_jugador l where l.tutor_id = v_tl.id and app.usuario_puede_alumno(p_usuario, l.jugador_id))) then
        raise exception 'TUTOR_EXISTENTE' using errcode = '23505';
      end if;
      update tutor_legal set nombre = t ->> 'nombre', apellidos = t ->> 'apellidos',
             telefono_movil = t ->> 'telefono_movil', telefono_alternativo = nullif(t ->> 'telefono_alternativo', ''),
             email = t ->> 'email', direccion = nullif(t ->> 'direccion', ''),
             usuario_id = case when coalesce((t ->> 'es_usuario_actual')::boolean, false) and usuario_id is null
                               then p_usuario else usuario_id end
       where id = v_tl.id;
      v_tid := v_tl.id;
    else
      insert into tutor_legal (organizacion_id, usuario_id, nombre, apellidos, documento_numero, telefono_movil,
                               telefono_alternativo, email, direccion)
        values (v_org, case when coalesce((t ->> 'es_usuario_actual')::boolean, false) then p_usuario end,
                t ->> 'nombre', t ->> 'apellidos', trim(t ->> 'documento_numero'), t ->> 'telefono_movil',
                nullif(t ->> 'telefono_alternativo', ''), t ->> 'email', nullif(t ->> 'direccion', ''))
        returning id into v_tid;
    end if;
    if coalesce((t ->> 'es_usuario_actual')::boolean, false) then v_actual := v_actual + 1; end if;
    if coalesce((t ->> 'es_firmante_principal')::boolean, false) then v_firm := v_tid; end if;
    v_tids := v_tids || v_tid;
  end loop;
  if v_nuevo_j and not v_admin and v_actual <> 1 then raise exception 'TUTOR_ACTUAL_REQUERIDO' using errcode = '23514'; end if;

  delete from tutor_legal_jugador where jugador_id = v_j and tutor_id <> all (v_tids);
  for i in 0 .. v_n - 1 loop
    t := p -> 'tutores' -> i;
    insert into tutor_legal_jugador (tutor_id, jugador_id, relacion, restricciones_recogida)
      values (v_tids[i + 1], v_j, (t ->> 'relacion')::relacion_tutor_tipo, nullif(t ->> 'restricciones_recogida', ''))
    on conflict (tutor_id, jugador_id) do update set relacion = excluded.relacion,
      restricciones_recogida = excluded.restricciones_recogida;
    -- mantiene el acceso de las pantallas existentes (tutor_jugador) para la cuenta de este usuario
    if coalesce((t ->> 'es_usuario_actual')::boolean, false) then
      insert into tutor_jugador (tutor_usuario_id, jugador_id, parentesco)
        values (p_usuario, v_j, lower(t ->> 'relacion')) on conflict do nothing;
    end if;
  end loop;

  -- ── Personas autorizadas ──
  delete from persona_autorizada where jugador_id = v_j;
  for x in select * from jsonb_array_elements(coalesce(p -> 'autorizados', '[]'::jsonb)) loop
    insert into persona_autorizada (jugador_id, nombre, apellidos, telefono, parentesco, documento_numero)
      values (v_j, x ->> 'nombre', x ->> 'apellidos', x ->> 'telefono', x ->> 'parentesco', nullif(x ->> 'documento_numero', ''));
  end loop;

  -- ── Inscripción ──
  select id, estado into v_ie, v_estado from inscripcion_escuela where jugador_id = v_j and temporada = v_temp;
  if v_ie is not null and v_estado = 'BAJA' and not v_admin then raise exception 'INSCRIPCION_EN_BAJA' using errcode = '42501'; end if;
  if v_ie is null then
    insert into inscripcion_escuela (organizacion_id, jugador_id, temporada, nivel, experiencia_anios, experiencia_club,
        objetivo, modalidad, modalidad_otra, preferencia_texto, tramita_licencia, seguro_accidentes, seguro_aseguradora,
        seguro_poliza, firmante_tutor_id, firmada_por)
      values (v_org, v_j, v_temp, (p #>> '{deportivos,nivel}')::nivel_tipo,
        nullif(p #>> '{deportivos,experiencia_anios}', '')::smallint, nullif(p #>> '{deportivos,experiencia_club}', ''),
        nullif(p #>> '{deportivos,objetivo}', '')::objetivo_tipo, (p #>> '{deportivos,modalidad}')::modalidad_tipo,
        nullif(p #>> '{deportivos,modalidad_otra}', ''), nullif(p #>> '{deportivos,preferencia_texto}', ''),
        coalesce((p #>> '{licencia,tramita_licencia}')::boolean, false),
        coalesce(nullif(p #>> '{licencia,seguro}', '')::seguro_tipo, 'INCLUIDO_POR_ESCUELA'),
        nullif(p #>> '{licencia,aseguradora}', ''), nullif(p #>> '{licencia,poliza}', ''), v_firm, p_usuario)
      returning id into v_ie;
    v_nuevo_i := true;
  else
    update inscripcion_escuela set nivel = (p #>> '{deportivos,nivel}')::nivel_tipo,
        experiencia_anios = nullif(p #>> '{deportivos,experiencia_anios}', '')::smallint,
        experiencia_club = nullif(p #>> '{deportivos,experiencia_club}', ''),
        objetivo = nullif(p #>> '{deportivos,objetivo}', '')::objetivo_tipo,
        modalidad = (p #>> '{deportivos,modalidad}')::modalidad_tipo,
        modalidad_otra = nullif(p #>> '{deportivos,modalidad_otra}', ''),
        preferencia_texto = nullif(p #>> '{deportivos,preferencia_texto}', ''),
        tramita_licencia = coalesce((p #>> '{licencia,tramita_licencia}')::boolean, false),
        seguro_accidentes = coalesce(nullif(p #>> '{licencia,seguro}', '')::seguro_tipo, 'INCLUIDO_POR_ESCUELA'),
        seguro_aseguradora = nullif(p #>> '{licencia,aseguradora}', ''), seguro_poliza = nullif(p #>> '{licencia,poliza}', ''),
        firmante_tutor_id = v_firm, firmada_en = now(), firmada_por = p_usuario
     where id = v_ie;
  end if;

  delete from inscripcion_franja where inscripcion_id = v_ie;
  insert into inscripcion_franja (inscripcion_id, dia, tramo)
    select v_ie, (e ->> 'dia')::smallint, (e ->> 'tramo')::tramo_tipo from jsonb_array_elements(coalesce(p -> 'franjas', '[]'::jsonb)) e
    on conflict do nothing;

  -- ── Salud (ya cifrada) ──
  insert into inscripcion_salud (inscripcion_id, datos_cifrados, key_version)
    values (v_ie, decode(v_sal ->> 'datos_cifrados', 'base64'), (v_sal ->> 'key_version')::smallint)
  on conflict (inscripcion_id) do update set datos_cifrados = excluded.datos_cifrados,
    key_version = excluded.key_version, updated_at = now();

  -- ── Pago ──
  select mandato_referencia into v_ref from inscripcion_pago where inscripcion_id = v_ie;
  if (v_pago ->> 'forma_pago') = 'DOMICILIACION' then v_ref := coalesce(v_ref, 'MND-' || upper(substr(replace(v_ie::text, '-', ''), 1, 12))); else v_ref := null; end if;
  insert into inscripcion_pago (inscripcion_id, periodicidad, forma_pago, titular_cuenta, iban_cifrado, key_version,
      mandato_referencia, mandato_fecha, mandato_aceptado, fact_razon_social, fact_nif, fact_direccion, descuentos)
    values (v_ie, (v_pago ->> 'periodicidad')::periodicidad_tipo, (v_pago ->> 'forma_pago')::forma_pago_tipo,
      nullif(v_pago ->> 'titular_cuenta', ''),
      case when v_pago ->> 'iban_cifrado' is not null then decode(v_pago ->> 'iban_cifrado', 'base64') end,
      nullif(v_pago ->> 'key_version', '')::smallint,
      v_ref, case when v_ref is not null then current_date end,
      coalesce((v_pago ->> 'mandato_sepa_aceptado')::boolean, false),
      nullif(v_pago ->> 'fact_razon_social', ''), nullif(v_pago ->> 'fact_nif', ''), nullif(v_pago ->> 'fact_direccion', ''),
      coalesce((select array_agg(d::descuento_tipo) from jsonb_array_elements_text(coalesce(v_pago -> 'descuentos', '[]'::jsonb)) d), '{}'))
  on conflict (inscripcion_id) do update set periodicidad = excluded.periodicidad, forma_pago = excluded.forma_pago,
    titular_cuenta = excluded.titular_cuenta, iban_cifrado = excluded.iban_cifrado, key_version = excluded.key_version,
    mandato_referencia = excluded.mandato_referencia,
    mandato_fecha = case when excluded.mandato_referencia is null then null
                         else coalesce(inscripcion_pago.mandato_fecha, excluded.mandato_fecha) end,
    mandato_aceptado = excluded.mandato_aceptado, fact_razon_social = excluded.fact_razon_social,
    fact_nif = excluded.fact_nif, fact_direccion = excluded.fact_direccion, descuentos = excluded.descuentos,
    updated_at = now();

  -- ── Consentimientos: solo se inserta una fila nueva si cambia el último estado ──
  insert into consentimiento (inscripcion_id, tipo, aceptado, texto_version, usuario_id)
    select v_ie, (e ->> 'tipo')::consentimiento_tipo, (e ->> 'aceptado')::boolean, (e ->> 'texto_version')::int, p_usuario
    from jsonb_array_elements(coalesce(p -> 'consentimientos', '[]'::jsonb)) e
    where not exists (
      select 1 from (select c.aceptado, c.texto_version from consentimiento c
                     where c.inscripcion_id = v_ie and c.tipo = (e ->> 'tipo')::consentimiento_tipo
                     order by c.otorgado_en desc, c.id desc limit 1) u
      where u.aceptado = (e ->> 'aceptado')::boolean and u.texto_version = (e ->> 'texto_version')::int);

  -- ── Registro de accesos (sin contenido) y limpieza del borrador ──
  insert into registro_acceso (usuario_id, recurso, recurso_id, accion)
    select p_usuario, r, v_ie, case when v_nuevo_i then 'CREAR' else 'EDITAR' end
    from unnest(array['inscripcion_escuela', 'inscripcion_salud', 'inscripcion_pago']) r;
  if nullif(p ->> 'borrador_id', '') is not null then
    delete from borrador_inscripcion where id = (p ->> 'borrador_id')::uuid and usuario_id = p_usuario;
  end if;

  return jsonb_build_object('inscripcion_id', v_ie, 'jugador_id', v_j);
end $$;

-- Solo la Edge Function (service_role) puede llamarla.
revoke execute on function public.guardar_inscripcion_servidor(uuid, jsonb) from public, anon, authenticated;
