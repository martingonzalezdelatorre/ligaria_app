-- Ligaria · 0008 · Roles y permisos de la inscripción de menores
--
--   Tutor           → ve y edita solo las inscripciones de sus alumnos (leer_inscripcion_servidor + guardado).
--   Administración  → ve y gestiona todas las de su escuela (estado, grupo, pista, entrenador…).
--   Entrenador      → ve SOLO nivel, grupo, alergias y contacto de emergencia (y el nombre, que ya veía en su
--                     plantilla) de los alumnos de SUS grupos. El filtrado se hace en el servidor: las alergias
--                     y el contacto están dentro del bloque de salud cifrado, que solo descifra la Edge Function
--                     `leer-inscripcion` tras devolver aquí un perfil «ENTRENADOR». El entrenador no tiene acceso
--                     directo a ninguna tabla de inscripción.
--   Todo acceso a datos sensibles queda en registro_acceso (quién, qué, cuándo; sin contenido).

-- ───────── Reglas de gestión de la administración ─────────
-- grupo, pista y entrenador deben ser de la misma escuela.
create function app.inscripcion_admin_coherente() returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
begin
  if new.grupo_equipo_id is not null
     and not exists (select 1 from equipo where id = new.grupo_equipo_id and organizacion_id = new.organizacion_id) then
    raise exception 'GRUPO_INVALIDO' using errcode = '23514';
  end if;
  if new.pista_id is not null
     and not exists (select 1 from pista p join sede s on s.id = p.sede_id where p.id = new.pista_id and s.organizacion_id = new.organizacion_id) then
    raise exception 'PISTA_INVALIDA' using errcode = '23514';
  end if;
  if new.entrenador_usuario_id is not null and not app.es_entrenador_de_org(new.entrenador_usuario_id, new.organizacion_id) then
    raise exception 'ENTRENADOR_INVALIDO' using errcode = '23514';
  end if;
  return new;
end $$;
create trigger trg_inscripcion_admin_coherente before insert or update of grupo_equipo_id, pista_id, entrenador_usuario_id
  on public.inscripcion_escuela for each row execute function app.inscripcion_admin_coherente();

-- ───────── Entrenador: a qué alumnos accede ─────────
-- Rol de entrenador en la escuela y alumno en uno de sus grupos (o asignado a él), no dado de baja.
create function app.usuario_entrena_inscripcion(u uuid, i uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from inscripcion_escuela ie
    where ie.id = i and ie.estado <> 'BAJA'
      and app.es_entrenador_de_org(u, ie.organizacion_id)
      and (ie.entrenador_usuario_id = u
           or exists (select 1 from entrenador_equipo ee where ee.equipo_id = ie.grupo_equipo_id and ee.usuario_id = u)))
$$;
revoke execute on function app.usuario_entrena_inscripcion(uuid, uuid) from public, anon, authenticated;

-- Lista de alumnos del entrenador: solo identificador, nombre, nivel y grupo (nada de salud ni contacto).
create function public.mis_alumnos_entrenador()
returns table (inscripcion_id uuid, nombre text, apellidos text, nivel nivel_tipo, grupo text)
language sql stable security definer set search_path = public, pg_temp as $$
  select ie.id, j.nombre, j.apellidos, ie.nivel, e.nombre
  from inscripcion_escuela ie
  join jugador j on j.id = ie.jugador_id
  left join equipo e on e.id = ie.grupo_equipo_id
  where auth.uid() is not null and app.usuario_entrena_inscripcion(auth.uid(), ie.id)
  order by j.apellidos, j.nombre
$$;
revoke execute on function public.mis_alumnos_entrenador() from public, anon;
grant execute on function public.mis_alumnos_entrenador() to authenticated;

-- ───────── Tutor y administración: mis inscripciones ─────────
-- Vista de lectura (sin datos sensibles) para listar. Se filtra con app.ve_inscripcion (usa auth.uid()).
create view public.v_mis_inscripciones as
select ie.id, ie.organizacion_id, ie.jugador_id, j.nombre, j.apellidos, ie.temporada, ie.estado, ie.nivel,
       ie.grupo_equipo_id, e.nombre as grupo, ie.numero_alumno, ie.fecha_inscripcion
from public.inscripcion_escuela ie
join public.jugador j on j.id = ie.jugador_id
left join public.equipo e on e.id = ie.grupo_equipo_id
where app.ve_inscripcion(ie.id);
revoke all on public.v_mis_inscripciones from anon;
grant select on public.v_mis_inscripciones to authenticated;

-- ───────── Lectura con datos sensibles (solo la Edge Function, con service_role) ─────────
-- La inscripción en el mismo formato JSON que usa el formulario, SIN los datos cifrados (salud, IBAN).
create function app.inscripcion_a_json(i uuid, u uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'organizacion_id', ie.organizacion_id, 'temporada', ie.temporada, 'jugador_id', ie.jugador_id,
    'alumno', jsonb_build_object(
      'nombre', j.nombre, 'apellidos', j.apellidos, 'fecha_nacimiento', j.fecha_nacimiento, 'sexo', f.sexo,
      'documento_tipo', f.documento_tipo, 'documento_numero', f.documento_numero, 'nacionalidad', f.nacionalidad,
      'direccion', f.direccion, 'codigo_postal', f.codigo_postal, 'localidad', f.localidad,
      'custodia_compartida', coalesce(f.custodia_compartida, false), 'puede_irse_solo', coalesce(f.puede_irse_solo, false)),
    'deportivos', jsonb_build_object(
      'nivel', ie.nivel, 'experiencia_anios', ie.experiencia_anios, 'experiencia_club', ie.experiencia_club,
      'objetivo', ie.objetivo, 'mano_dominante', j.mano_dominante, 'modalidad', ie.modalidad,
      'modalidad_otra', ie.modalidad_otra, 'preferencia_texto', ie.preferencia_texto),
    'franjas', coalesce((select jsonb_agg(jsonb_build_object('dia', fr.dia, 'tramo', fr.tramo) order by fr.dia, fr.tramo)
                         from inscripcion_franja fr where fr.inscripcion_id = ie.id), '[]'::jsonb),
    'tutores', coalesce((select jsonb_agg(jsonb_build_object(
                  'nombre', t.nombre, 'apellidos', t.apellidos, 'documento_numero', t.documento_numero,
                  'relacion', l.relacion, 'telefono_movil', t.telefono_movil, 'telefono_alternativo', t.telefono_alternativo,
                  'email', t.email, 'direccion', t.direccion, 'es_firmante_principal', t.id = ie.firmante_tutor_id,
                  'es_usuario_actual', t.usuario_id is not distinct from u and u is not null,
                  'restricciones_recogida', l.restricciones_recogida)
                  order by (t.id = ie.firmante_tutor_id) desc, t.created_at)
                from tutor_legal_jugador l join tutor_legal t on t.id = l.tutor_id where l.jugador_id = ie.jugador_id), '[]'::jsonb),
    'autorizados', coalesce((select jsonb_agg(jsonb_build_object(
                  'nombre', a.nombre, 'apellidos', a.apellidos, 'telefono', a.telefono, 'parentesco', a.parentesco,
                  'documento_numero', a.documento_numero) order by a.apellidos, a.nombre)
                from persona_autorizada a where a.jugador_id = ie.jugador_id), '[]'::jsonb),
    'pago', jsonb_build_object(
      'periodicidad', p.periodicidad, 'forma_pago', p.forma_pago, 'titular_cuenta', p.titular_cuenta,
      'mandato_sepa_aceptado', coalesce(p.mandato_aceptado, false), 'fact_razon_social', p.fact_razon_social,
      'fact_nif', p.fact_nif, 'fact_direccion', p.fact_direccion, 'descuentos', to_jsonb(coalesce(p.descuentos, '{}'))),
    'licencia', jsonb_build_object('tramita_licencia', ie.tramita_licencia, 'seguro', ie.seguro_accidentes,
      'aseguradora', ie.seguro_aseguradora, 'poliza', ie.seguro_poliza),
    'consentimientos', coalesce((select jsonb_agg(jsonb_build_object('tipo', c.tipo, 'aceptado', c.aceptado, 'texto_version', c.texto_version))
                from (select distinct on (tipo) tipo, aceptado, texto_version from consentimiento
                      where inscripcion_id = ie.id order by tipo, otorgado_en desc, id desc) c), '[]'::jsonb))
  from inscripcion_escuela ie
  join jugador j on j.id = ie.jugador_id
  left join alumno_ficha f on f.jugador_id = ie.jugador_id
  left join inscripcion_pago p on p.inscripcion_id = ie.id
  where ie.id = i
$$;
revoke execute on function app.inscripcion_a_json(uuid, uuid) from public, anon, authenticated;

-- Decide el perfil de acceso (nunca lo elige el cliente) y devuelve solo lo que ese perfil puede ver.
--   COMPLETO   → administración de la escuela o tutor del alumno: datos + bloques cifrados (salud, IBAN).
--   ENTRENADOR → solo nivel, grupo y el bloque de salud cifrado (la Edge Function extrae alergias y contacto).
create function public.leer_inscripcion_servidor(p_usuario uuid, p_inscripcion uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare ie inscripcion_escuela; s inscripcion_salud; p inscripcion_pago; j jugador; v_grupo text;
begin
  select * into ie from inscripcion_escuela where id = p_inscripcion;
  if not found or p_usuario is null then raise exception 'SIN_PERMISO' using errcode = '42501'; end if;
  select * into s from inscripcion_salud where inscripcion_id = ie.id;
  select * into p from inscripcion_pago where inscripcion_id = ie.id;

  if app.usuario_admin_org(p_usuario, ie.organizacion_id) or app.usuario_puede_alumno(p_usuario, ie.jugador_id) then
    insert into registro_acceso (usuario_id, recurso, recurso_id, accion)
      select p_usuario, r, ie.id, 'LEER' from unnest(array['inscripcion_escuela', 'inscripcion_salud', 'inscripcion_pago']) r;
    return jsonb_build_object(
      'perfil', 'COMPLETO', 'inscripcion_id', ie.id, 'estado', ie.estado,
      'datos', app.inscripcion_a_json(ie.id, p_usuario),
      'salud_b64', replace(encode(s.datos_cifrados, 'base64'), E'\n', ''), 'salud_key_version', s.key_version,
      'iban_b64', replace(encode(p.iban_cifrado, 'base64'), E'\n', ''), 'iban_key_version', p.key_version);
  elsif app.usuario_entrena_inscripcion(p_usuario, ie.id) then
    select * into j from jugador where id = ie.jugador_id;
    select e.nombre into v_grupo from equipo e where e.id = ie.grupo_equipo_id;
    insert into registro_acceso (usuario_id, recurso, recurso_id, accion) values (p_usuario, 'inscripcion_salud', ie.id, 'LEER');
    return jsonb_build_object(
      'perfil', 'ENTRENADOR', 'inscripcion_id', ie.id, 'nombre', j.nombre, 'apellidos', j.apellidos,
      'nivel', ie.nivel, 'grupo', v_grupo,
      'salud_b64', replace(encode(s.datos_cifrados, 'base64'), E'\n', ''), 'salud_key_version', s.key_version);
  end if;
  raise exception 'SIN_PERMISO' using errcode = '42501';
end $$;
revoke execute on function public.leer_inscripcion_servidor(uuid, uuid) from public, anon, authenticated;
