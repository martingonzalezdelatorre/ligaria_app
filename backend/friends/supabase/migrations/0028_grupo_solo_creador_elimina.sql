-- =====================================================================
-- Ligaria Friends - Solo el creador puede eliminar el grupo.
-- Los demás administradores siguen gestionando el grupo (nombre, miembros, ligas, código),
-- pero eliminarlo por completo (con todas sus ligas, partidos y amistosos) es del creador.
-- Un grupo cuyo creador ya no existe (cuenta borrada: creado_por = null) solo se elimina
-- desde el panel de administración (service_role).
-- =====================================================================

drop policy grupo_del on public.grupo;
create policy grupo_del on public.grupo for delete to authenticated
  using (creado_por = (select auth.uid()) and app.es_admin_grupo(id));
