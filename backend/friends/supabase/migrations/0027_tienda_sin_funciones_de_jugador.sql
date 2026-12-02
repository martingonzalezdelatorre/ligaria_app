-- =====================================================================
-- Ligaria Friends - Las cuentas TIENDA no usan las funciones de jugador.
-- Una cuenta TIENDA (perfil.tipo_cuenta = 'TIENDA') solo gestiona su catálogo y sus pedidos.
-- Hasta ahora la UI no le ofrecía grupos, amistosos, amigos ni mensajes, pero la API sí los permitía
-- y aparecía en la búsqueda de jugadores. Ahora:
--   * no puede crear ni unirse a grupos, crear amistosos, tener amigos ni enviar/recibir mensajes
--     (triggers sobre las tablas, así vale cualquier ruta de acceso);
--   * no aparece en buscar_jugadores ni en la búsqueda, y no puede buscar;
--   * nadie puede tratar con ella (mensaje, WhatsApp, añadirla como amiga).
-- Las operaciones sin usuario (service_role, mantenimiento) no se ven afectadas.
-- =====================================================================

create function app.es_cuenta_tienda(u uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.perfil p where p.id = u and p.tipo_cuenta = 'TIENDA')
$$;
revoke execute on function app.es_cuenta_tienda(uuid) from public, anon;
grant execute on function app.es_cuenta_tienda(uuid) to authenticated;

-- Trigger genérico: recibe como argumentos las columnas (uuid de usuario) a comprobar.
create function public.bloquear_cuenta_tienda() returns trigger
language plpgsql security definer set search_path = '' as $$
declare col text; v uuid;
begin
  foreach col in array tg_argv loop
    v := nullif(to_jsonb(new) ->> col, '')::uuid;
    if v is not null and app.es_cuenta_tienda(v) then
      raise exception 'Las cuentas de tienda no pueden usar las funciones de jugador.' using errcode = '42501';
    end if;
  end loop;
  return new;
end;
$$;
revoke execute on function public.bloquear_cuenta_tienda() from public, anon, authenticated;

create trigger trg_grupo_sin_tienda          before insert on public.grupo
  for each row execute function public.bloquear_cuenta_tienda('creado_por');
create trigger trg_grupo_miembro_sin_tienda  before insert on public.grupo_miembro
  for each row execute function public.bloquear_cuenta_tienda('usuario_id');
create trigger trg_amistoso_sin_tienda       before insert on public.amistoso
  for each row execute function public.bloquear_cuenta_tienda('creado_por');
create trigger trg_amistoso_jugador_sin_tienda before insert on public.amistoso_jugador
  for each row execute function public.bloquear_cuenta_tienda('usuario_id');
create trigger trg_participante_jugador_sin_tienda before insert on public.participante_jugador
  for each row execute function public.bloquear_cuenta_tienda('usuario_id');
create trigger trg_contacto_sin_tienda       before insert on public.contacto
  for each row execute function public.bloquear_cuenta_tienda('usuario_id', 'contacto_id');
create trigger trg_mensaje_sin_tienda        before insert on public.mensaje
  for each row execute function public.bloquear_cuenta_tienda('de', 'para');

-- Tratar con alguien (mensaje, WhatsApp, añadir amigo): ninguna de las dos partes puede ser tienda.
create or replace function app.puede_tratar(u uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select u is not null
     and u <> (select auth.uid())
     and not app.es_cuenta_tienda((select auth.uid()))
     and not app.es_cuenta_tienda(u)
     and (app.comparte_grupo(u)
          or app.es_contacto(u)
          or exists (select 1 from public.contacto c
                     where c.usuario_id = u and c.contacto_id = (select auth.uid()))
          or exists (select 1 from public.perfil p where p.id = u and p.buscable))
$$;

-- Búsqueda de jugadores: solo cuentas JUGADOR, y una tienda no obtiene resultados.
create or replace function public.buscar_jugadores(
  p_texto text default null, p_provincia text default null,
  p_localidad text default null, p_limite int default 50)
returns table (id uuid, nombre text, provincia text, localidad text,
               es_amigo boolean, tiene_whatsapp boolean)
language sql stable security definer set search_path = '' as $$
  select pf.id,
         coalesce(nullif(btrim(pf.apodo), ''),
                  nullif(btrim(coalesce(pf.nombre, '') || ' ' || coalesce(pf.apellidos, '')), ''),
                  'Jugador'),
         pf.provincia,
         pf.localidad,
         (app.es_contacto(pf.id) or app.comparte_grupo(pf.id)),
         (pf.telefono_visible and nullif(btrim(coalesce(pf.telefono, '')), '') is not null)
  from public.perfil pf
  where (select auth.uid()) is not null
    and not app.es_cuenta_tienda((select auth.uid()))
    and pf.tipo_cuenta = 'JUGADOR'
    and pf.id <> (select auth.uid())
    and pf.buscable
    and (nullif(btrim(coalesce(p_texto, '')), '') is null
         or (coalesce(pf.apodo, '') || ' ' || coalesce(pf.nombre, '') || ' ' || coalesce(pf.apellidos, ''))
            ilike '%' || btrim(p_texto) || '%')
    and (nullif(btrim(coalesce(p_provincia, '')), '') is null
         or lower(btrim(coalesce(pf.provincia, ''))) = lower(btrim(p_provincia)))
    and (nullif(btrim(coalesce(p_localidad, '')), '') is null
         or lower(btrim(coalesce(pf.localidad, ''))) like '%' || lower(btrim(p_localidad)) || '%')
  order by 5 desc, 2
  limit least(greatest(coalesce(p_limite, 50), 1), 100)
$$;

-- Las tiendas existentes dejan de estar marcadas como buscables.
update public.perfil set buscable = false where tipo_cuenta = 'TIENDA' and buscable;
