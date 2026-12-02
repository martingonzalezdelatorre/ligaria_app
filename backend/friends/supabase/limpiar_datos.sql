-- ⚠️  DESTRUCTIVO E IRREVERSIBLE  ⚠️
-- Borra TODOS los datos de usuarios y generados por la app en Ligaria Friends (perfiles, grupos, ligas,
-- partidos, amistosos, reservas, pedidos, mensajes, notificaciones) y TODOS los usuarios (auth.users).
-- Borra también el catálogo de Store (comercio, producto, pista).
-- CONSERVA el esquema y las funciones: no hace falta volver a aplicar migraciones.
-- No borra las imágenes del bucket 'store': Supabase no permite hacerlo por SQL.
-- Haz una copia antes si hay algo que quieras conservar (Database → Backups).
-- Ejecútalo en el SQL Editor del proyecto vzfgmodarizrnjewbeiy.

begin;

-- TRUNCATE no dispara los triggers de borrado. Sin CASCADE a propósito.
truncate table
  public.pedido,
  public.reserva,
  public.mensaje,
  public.contacto,
  public.notificacion_preferencia,
  public.notificacion,
  public.borrado_autorizacion,
  public.resultado_puntos,
  public.resultado_confirmacion,
  public.marcador_vivo,
  public.set_partido,
  public.amistoso_jugador,
  public.amistoso,
  public.partido,
  public.participante_jugador,
  public.participante,
  public.liga,
  public.grupo_miembro,
  public.grupo,
  public.producto,
  public.pista,
  public.comercio
restart identity;

delete from auth.users;  -- perfiles, identidades y sesiones caen en cascada

commit;
