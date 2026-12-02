-- =====================================================================
-- Ligaria Friends - Privilegios mínimos sobre las tablas de `public`.
-- Supabase concede por defecto ALL sobre las tablas nuevas de `public` a anon y authenticated
-- (default privileges). Con eso, los `grant update (columnas)` de las migraciones anteriores NO
-- restringían nada (el privilegio de tabla ya cubría todas las columnas) y solo quedaba la RLS:
-- un jugador podía cambiar su tipo_cuenta/email, un admin reescribir grupo.creado_por o
-- grupo_miembro.usuario_id, etc.
-- Aquí se revoca todo y se vuelve a conceder exactamente lo que ya definían 0002–0022.
-- Idempotente: se puede ejecutar aunque el proyecto no tuviera privilegios por defecto.
-- Los privilegios de service_role (panel de administración, Edge Functions) no se tocan.
-- =====================================================================

revoke all on all tables    in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- Las tablas futuras ya no se abren solas: cada migración debe hacer su propio `grant`.
alter default privileges in schema public revoke all on tables    from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;

-- ---------------------------------------------------------------------
-- Lectura (la RLS decide qué filas)
-- ---------------------------------------------------------------------
grant select on
  public.perfil, public.grupo, public.grupo_miembro, public.liga, public.participante,
  public.participante_jugador, public.partido, public.set_partido, public.clasificacion,
  public.amistoso, public.amistoso_jugador, public.marcador_vivo, public.resultado_confirmacion,
  public.resultado_puntos, public.comercio, public.producto, public.pista, public.reserva,
  public.pedido, public.notificacion, public.notificacion_preferencia, public.contacto,
  public.mensaje,
  public.v_mis_grupos, public.v_ligas, public.v_partidos_liga, public.v_ranking_grupo,
  public.v_amistosos, public.v_confirmaciones, public.v_mis_contactos
  to authenticated;

-- ---------------------------------------------------------------------
-- Escritura directa (el resto se escribe solo por RPC security definer)
-- ---------------------------------------------------------------------
-- perfil: solo los campos de ajustes; nunca id, email, tipo_cuenta ni created_at.
grant update (nombre, apodo, avatar_url, mano_dominante, nivel,
              ranking_global, apellidos, localidad, provincia, ranking_provincia, ranking_localidad,
              notificaciones, telefono, telefono_visible, buscable)
  on public.perfil to authenticated;

-- grupo / grupo_miembro: nombre y descripción; rol y alias; nunca creado_por, código ni claves.
grant update (nombre, descripcion) on public.grupo to authenticated;
grant delete on public.grupo to authenticated;
grant update (rol, alias) on public.grupo_miembro to authenticated;
grant delete on public.grupo_miembro to authenticated;

-- ligas y partidos
grant insert, update, delete on
  public.liga, public.participante, public.participante_jugador, public.partido
  to authenticated;

-- amistosos, contactos y reservas
grant delete on public.amistoso to authenticated;
grant delete on public.contacto to authenticated;
grant delete on public.reserva  to authenticated;

-- tienda: catálogo propio y datos del comercio (no owner_id ni tipo)
grant insert, update, delete on public.producto to authenticated;
grant update (nombre, descripcion, ciudad) on public.comercio to authenticated;

-- notificaciones: marcar leída y gestionar preferencias propias
grant update (leida_at) on public.notificacion to authenticated;
grant insert, update on public.notificacion_preferencia to authenticated;
