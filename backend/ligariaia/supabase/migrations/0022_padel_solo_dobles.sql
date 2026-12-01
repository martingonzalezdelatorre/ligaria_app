-- =====================================================================
-- En pádel solo se juegan dobles: los partidos de una competición de pádel son siempre DOBLES,
-- se creen como se creen (liga, grupos, cuadro, playoff o rondas siguientes). El número de
-- partidos por encuentro no cambia: donde había 2 individuales y 1 dobles quedan 3 dobles.
-- Los partidos de pádel ya creados se convierten.
-- Requisito: las migraciones se aplican en orden.
-- =====================================================================
create function app.partido_padel_en_dobles() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if exists (select 1 from competicion c
             where c.id = app.comp_de_encuentro(new.encuentro_id) and c.deporte = 'PADEL') then
    new.tipo := 'DOBLES';
  end if;
  return new;
end $$;
revoke execute on function app.partido_padel_en_dobles() from public;

create trigger trg_partido_padel_en_dobles
  before insert or update of tipo, encuentro_id on public.partido
  for each row execute function app.partido_padel_en_dobles();

update public.partido p set tipo = 'DOBLES'
 where p.tipo <> 'DOBLES'
   and exists (select 1 from competicion c
               where c.id = app.comp_de_encuentro(p.encuentro_id) and c.deporte = 'PADEL');
