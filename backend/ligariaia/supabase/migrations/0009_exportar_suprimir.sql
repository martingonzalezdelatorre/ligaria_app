-- Ligaria · 0009 · Derechos del interesado: exportación (acceso/portabilidad) y supresión
--
-- Exportación: tutor del alumno o administración de la escuela. Devuelve TODO lo guardado del alumno (con salud e
--   IBAN todavía cifrados: los descifra la Edge Function `derechos-alumno`). Queda en registro_acceso.
-- Supresión: solo la administración de la escuela (responsable del tratamiento). El tutor la solicita a la escuela.
--   El servidor decide el modo, nunca el cliente:
--     · ANONIMIZADO → si hay datos de facturación dentro del plazo de conservación (config_escuela.retencion_anios)
--                     o el alumno consta en partidos (la FK lo impide). Se borra todo dato identificativo, salud,
--                     IBAN y mandato; se conserva lo mínimo (temporada, estado, forma de pago, datos de factura,
--                     consentimientos como prueba).
--     · ELIMINADO   → en cualquier otro caso: borrado completo.
--   Todo queda en registro_acceso (sin contenido).

-- PLACEHOLDER: plazo de conservación de datos de facturación, en años. Debe fijarlo el DPO/asesoría fiscal.
alter table public.config_escuela add column retencion_anios smallint not null default 6
  check (retencion_anios between 0 and 30);

-- Tras la anonimización ya no hay IBAN que exigir en las domiciliaciones.
alter table public.inscripcion_pago add column anonimizada boolean not null default false;
do $$
declare c record;
begin
  for c in select conname from pg_constraint
           where conrelid = 'public.inscripcion_pago'::regclass and contype = 'c'
             and (pg_get_constraintdef(oid) ilike '%iban_cifrado%') loop
    execute format('alter table public.inscripcion_pago drop constraint %I', c.conname);
  end loop;
end $$;
alter table public.inscripcion_pago
  add constraint inscripcion_pago_domiciliacion_ck check (anonimizada or forma_pago <> 'DOMICILIACION' or (
        nullif(trim(titular_cuenta), '') is not null and iban_cifrado is not null and key_version is not null
        and mandato_aceptado and nullif(trim(mandato_referencia), '') is not null and mandato_fecha is not null)),
  add constraint inscripcion_pago_iban_ck check (forma_pago = 'DOMICILIACION' or iban_cifrado is null);

-- ───────── Exportación ─────────
create function public.exportar_alumno_servidor(p_usuario uuid, p_jugador uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare j jugador; r jsonb;
begin
  select * into j from jugador where id = p_jugador;
  if not found or p_usuario is null or not app.usuario_puede_alumno(p_usuario, p_jugador) then
    raise exception 'SIN_PERMISO' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
      'inscripcion_id', ie.id, 'estado', ie.estado, 'fecha_inscripcion', ie.fecha_inscripcion,
      'fecha_inicio', ie.fecha_inicio, 'fecha_baja', ie.fecha_baja,
      'datos', app.inscripcion_a_json(ie.id, p_usuario),
      'salud_b64', replace(encode(s.datos_cifrados, 'base64'), E'\n', ''), 'salud_key_version', s.key_version,
      'iban_b64', replace(encode(p.iban_cifrado, 'base64'), E'\n', ''), 'iban_key_version', p.key_version,
      'mandato_referencia', p.mandato_referencia, 'mandato_fecha', p.mandato_fecha,
      'historial_consentimientos', coalesce((select jsonb_agg(jsonb_build_object(
            'tipo', c.tipo, 'aceptado', c.aceptado, 'texto_version', c.texto_version, 'otorgado_en', c.otorgado_en)
            order by c.otorgado_en, c.id) from consentimiento c where c.inscripcion_id = ie.id), '[]'::jsonb),
      'firmada_en', ie.firmada_en) order by ie.fecha_inscripcion, ie.id), '[]'::jsonb)
    into r
  from inscripcion_escuela ie
  left join inscripcion_salud s on s.inscripcion_id = ie.id
  left join inscripcion_pago p on p.inscripcion_id = ie.id
  where ie.jugador_id = p_jugador;

  insert into registro_acceso (usuario_id, recurso, recurso_id, accion) values (p_usuario, 'exportacion', p_jugador, 'EXPORTAR');
  return jsonb_build_object('jugador_id', p_jugador, 'inscripciones', r);
end $$;

-- ───────── Supresión ─────────
create function public.suprimir_alumno_servidor(p_usuario uuid, p_jugador uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  j jugador; v_ret smallint; v_retener boolean; v_modo text; v_tutores uuid[];
begin
  select * into j from jugador where id = p_jugador;
  if not found or p_usuario is null or j.organizacion_id is null
     or not app.usuario_admin_org(p_usuario, j.organizacion_id) then
    raise exception 'SIN_PERMISO' using errcode = '42501';
  end if;
  select coalesce((select retencion_anios from config_escuela where organizacion_id = j.organizacion_id), 6) into v_ret;

  v_retener := exists (select 1 from inscripcion_escuela ie join inscripcion_pago p on p.inscripcion_id = ie.id
                       where ie.jugador_id = p_jugador and ie.fecha_inscripcion + make_interval(years => v_ret) > current_date)
            or exists (select 1 from partido_jugador where jugador_id = p_jugador);
  v_modo := case when v_retener then 'ANONIMIZADO' else 'ELIMINADO' end;

  -- Tutores que solo lo son de este alumno (los compartidos con un hermano se conservan).
  select coalesce(array_agg(tj.tutor_id), '{}') into v_tutores from tutor_legal_jugador tj
   where tj.jugador_id = p_jugador
     and not exists (select 1 from tutor_legal_jugador o where o.tutor_id = tj.tutor_id and o.jugador_id <> p_jugador);

  delete from borrador_inscripcion where jugador_id = p_jugador;

  if v_retener then
    delete from inscripcion_salud where inscripcion_id in (select id from inscripcion_escuela where jugador_id = p_jugador);
    delete from inscripcion_franja where inscripcion_id in (select id from inscripcion_escuela where jugador_id = p_jugador);
    update inscripcion_pago set iban_cifrado = null, key_version = null, titular_cuenta = null, mandato_referencia = null,
           mandato_fecha = null, descuentos = '{}', anonimizada = true
     where inscripcion_id in (select id from inscripcion_escuela where jugador_id = p_jugador);
    update inscripcion_escuela set estado = 'BAJA', fecha_baja = coalesce(fecha_baja, current_date), experiencia_club = null,
           preferencia_texto = null, observaciones = null, seguro_aseguradora = null, seguro_poliza = null
     where jugador_id = p_jugador and (seguro_accidentes <> 'PROPIO');
    update inscripcion_escuela set estado = 'BAJA', fecha_baja = coalesce(fecha_baja, current_date), experiencia_club = null,
           preferencia_texto = null, observaciones = null
     where jugador_id = p_jugador and seguro_accidentes = 'PROPIO';
    delete from persona_autorizada where jugador_id = p_jugador;
    delete from alumno_ficha where jugador_id = p_jugador;
    delete from tutor_jugador where jugador_id = p_jugador;
    delete from equipo_miembro where jugador_id = p_jugador;
    -- los tutores solo de este alumno se vacían (el firmante sigue referenciado por la inscripción conservada)
    update tutor_legal set nombre = 'Suprimido', apellidos = 'Suprimido', documento_numero = 'SUPR-' || id::text,
           telefono_movil = '-', telefono_alternativo = null, email = '-', direccion = null, usuario_id = null
     where id = any (v_tutores);
    delete from tutor_legal_jugador where jugador_id = p_jugador;
    update jugador set nombre = 'Alumno', apellidos = 'Suprimido', fecha_nacimiento = null, genero = null, nivel = null,
           mano_dominante = null, usuario_id = null
     where id = p_jugador;
  else
    delete from jugador where id = p_jugador;   -- cascada: inscripciones, salud, pago, consentimientos, ficha, enlaces…
    delete from tutor_legal where id = any (v_tutores);
  end if;

  insert into registro_acceso (usuario_id, recurso, recurso_id, accion) values (p_usuario, 'supresion', p_jugador, 'SUPRIMIR');
  return jsonb_build_object('modo', v_modo);
end $$;

revoke execute on function public.exportar_alumno_servidor(uuid, uuid), public.suprimir_alumno_servidor(uuid, uuid)
  from public, anon, authenticated;
