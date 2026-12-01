-- =====================================================================
-- Reglas de marcador por competición (tenis y pádel): juegos por set, sets por partido (al mejor
-- de) y, opcionalmente, super tie-break en el set decisivo.
-- · Las competiciones sin reglas (las anteriores a esta migración) siguen admitiendo cualquier
--   marcador hasta que la organización las fije.
-- · Con reglas, cada partido anotado tiene que estar terminado y con marcadores posibles.
-- · Solo se pueden cambiar mientras no haya resultados.
-- Requisito: las migraciones se aplican en orden.
-- =====================================================================
alter table public.competicion
  add column juegos_por_set   smallint check (juegos_por_set in (4, 6, 9)),
  add column sets_por_partido smallint check (sets_por_partido in (1, 3, 5)),
  add column super_tiebreak   boolean not null default false,
  add constraint competicion_marcador_completo
    check ((juegos_por_set is null) = (sets_por_partido is null));

create function public.configurar_marcador(
  p_competicion uuid, p_juegos int, p_sets int, p_super_tiebreak boolean default false)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if not app.gestiona_comp(p_competicion) then
    raise exception 'sin permiso para cambiar las reglas' using errcode = '42501';
  end if;
  if exists (select 1 from set_partido s join partido p on p.id = s.partido_id
             where app.comp_de_encuentro(p.encuentro_id) = p_competicion) then
    raise exception 'ya hay resultados registrados; no se pueden cambiar las reglas' using errcode = '23514';
  end if;
  update competicion
     set juegos_por_set = p_juegos, sets_por_partido = p_sets,
         super_tiebreak = coalesce(p_super_tiebreak, false) and p_sets > 1
   where id = p_competicion;
end $$;
revoke execute on function public.configurar_marcador(uuid, int, int, boolean) from public, anon;
grant execute on function public.configurar_marcador(uuid, int, int, boolean) to authenticated;

-- ¿Es posible un set que gana quien hace «g» juegos frente a «p»?
-- A 4 o 6: dos de diferencia, o un juego más (g = n+1) tras empatar. A 9 se admite además 9-8.
create function app.set_posible(g int, p int, n int) returns boolean
language sql immutable as $$
  select (g = n and p between 0 and n - 2)
      or (g = n + 1 and p in (n - 1, n))
      or (n = 9 and g = 9 and p = 8)
$$;

create function app.validar_marcador_partido() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare c competicion; s record; g int; p int; necesarios int; wl int := 0; wv int := 0;
begin
  select co.* into c from partido pa
    join competicion co on co.id = app.comp_de_encuentro(pa.encuentro_id)
   where pa.id = new.partido_id;
  if c.juegos_por_set is null then return null; end if;
  necesarios := (c.sets_por_partido + 1) / 2;
  for s in select * from set_partido where partido_id = new.partido_id order by numero loop
    if wl = necesarios or wv = necesarios then
      raise exception 'marcador de set no válido: sobran sets, el partido ya estaba decidido'
        using errcode = '23514';
    end if;
    g := greatest(s.juegos_local, s.juegos_visitante);
    p := least(s.juegos_local, s.juegos_visitante);
    if c.super_tiebreak and s.numero = c.sets_por_partido then
      if not ((g = 10 and p <= 8) or (g > 10 and g - p = 2)) then
        raise exception 'marcador de set no válido: %-% en el super tie-break', s.juegos_local, s.juegos_visitante
          using errcode = '23514';
      end if;
    elsif not app.set_posible(g, p, c.juegos_por_set) then
      raise exception 'marcador de set no válido: %-% en un set a % juegos',
        s.juegos_local, s.juegos_visitante, c.juegos_por_set using errcode = '23514';
    end if;
    if s.juegos_local > s.juegos_visitante then wl := wl + 1; else wv := wv + 1; end if;
  end loop;
  if wl < necesarios and wv < necesarios then
    raise exception 'marcador de set no válido: faltan sets para decidir el partido' using errcode = '23514';
  end if;
  return null;
end $$;
revoke execute on function app.validar_marcador_partido() from public;

-- Diferido: se comprueba al terminar de guardar, con todos los sets del partido ya escritos.
create constraint trigger trg_validar_marcador
  after insert or update on public.set_partido
  deferrable initially deferred
  for each row execute function app.validar_marcador_partido();

create or replace view public.v_ligas as
  select c.id, c.nombre,
         case c.estado when 'INSCRIPCION_ABIERTA' then 'publicada' else lower(c.estado::text) end as estado,
         c.organizacion_id, c.deporte::text as deporte_id,
         case c.deporte when 'TENIS' then 'Tenis' else 'Pádel' end as deporte,
         c.tipo::text as tipo, c.fecha_inicio, c.fecha_fin, c.created_at,
         c.visibilidad::text as visibilidad,
         c.puntos_victoria::int as puntos_victoria, c.puntos_empate::int as puntos_empate,
         c.puntos_derrota::int as puntos_derrota,
         c.formato::text as formato,
         c.desempate,
         c.juegos_por_set::int as juegos_por_set, c.sets_por_partido::int as sets_por_partido,
         c.super_tiebreak
  from competicion c
  where app.ve_competicion(c.id);
