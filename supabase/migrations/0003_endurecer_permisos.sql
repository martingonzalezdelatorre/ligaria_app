-- 0003 · Endurece permisos detectados en la batería de pruebas por rol (INFORME_PRUEBAS_ROLES.md).

-- H2/H3 · El correo de public.usuario solo lo escribe el sistema (trigger de alta). Antes cualquier usuario
-- podía cambiar su `email` y capturar una invitación pendiente de otra persona (invitar_usuario busca por ese campo).
-- Desde ahora un usuario solo edita su nombre, apellidos y teléfono.
revoke update on public.usuario from authenticated;
grant update (nombre, apellidos, telefono) on public.usuario to authenticated;

-- H1 · Las inscripciones se crean solo con inscribir_equipo() (security definer), que aplica las reglas de
-- deporte, estado de la liga, ligas privadas y permiso sobre el equipo. Antes, quien gestionaba una liga podía
-- insertar por tabla cualquier equipo (de otra escuela) saltándose esas reglas.
drop policy insc_ins on public.inscripcion;
