# Informe de pruebas por rol — Ligaria Escuelas

Fecha: 2026-12-02 · Rama `main` (commit `69b1544`) · Flutter 3.44.2 · PGlite (Postgres en WASM)

## 1. Resumen ejecutivo

| Área | Resultado |
|---|---|
| Análisis estático (`flutter analyze`) | **Sin incidencias** |
| Tests Flutter existentes (42) | **42 / 42 OK** |
| Tests SQL existentes (RLS, calendario, seed) (21) | **21 / 21 OK** |
| **Nuevos** · UI por rol (`test/roles_ui_test.dart`) | **16 / 16 OK** |
| **Nuevos** · permisos por rol sobre el seed (`supabase/tests/roles.test.js`) | **57 / 57 OK** (54 + 3 de regresión de la migración 0003) |
| **Nuevos** · exploratorios (`supabase/tests/hallazgos.check.js`) | 9 OK · **8 señalan un punto débil** (§4; H1, H2 y H3 ya corregidos) |
| Humo en navegador (build demo, `main_demo.dart`) | Arranca, navega entre áreas, 0 errores de consola |

**Conclusión:** las funciones de los seis roles trabajan como está diseñado y el aislamiento entre organizaciones es sólido. Los 2 hallazgos de seguridad (H1 y H2/H3) **se han corregido en la migración `0003_endurecer_permisos.sql`** (ver §7); quedan hallazgos menores de robustez de datos (§4), ninguno bloquea el uso normal.

## 2. Alcance y limitaciones

- **Backend real no probado.** No hay `env.json` (solo `env.example.json`), así que no se ejecutó nada contra Supabase real. Las pruebas de base de datos usan PGlite con las migraciones `0001`/`0002` y una emulación mínima de `auth.uid()`. Quedan **sin probar**: envío de correos de Auth, confirmación de registro, el formulario de alta de `landing/`, y la configuración real del proyecto Supabase (por ejemplo, si exige confirmar el correo).
- **UI:** se verificó con tests de widgets (repositorio simulado) y con el build demo. El modo demo trae un único usuario con tres roles (jugador + entrenador + organizador): no permite recorrer superadmin, administrador de escuela ni tutor en el navegador, de ahí los tests de widgets por rol.
- No se modificó código de la aplicación. Sí se **añadieron 3 ficheros de test** y este informe (sin commit). `flutter pub get` regeneró ficheros de plugins; los revertí.

## 3. Resultados por rol

Usuarios del seed. ✅ = comprobado y correcto.

### 3.1 Administrador de plataforma (`superadmin`)
- ✅ Una pertenencia `ADMINISTRADOR` sin organización; área «Plataforma» con *Organizaciones* y *Ligas*.
- ✅ Ve las 4 organizaciones, los 25 jugadores, 6 equipos y la liga; ve usuarios de todas las organizaciones.
- ✅ Crea organizaciones y asigna administradores por invitación; puede crear ligas en cualquier organización.
- ✅ No puede invitar a nadie como `ADMINISTRADOR` («rol no invitable»).

### 3.2 Administrador de escuela (`ADMIN_ESCUELAS`)
- ✅ Área con *Usuarios, Jugadores y tutores, Equipos, Ligas, Mis ligas*.
- ✅ Solo ve su organización (8 jugadores, sus equipos); nada de otras escuelas.
- ✅ Alta, edición y baja de jugadores; alta de equipos; añadir jugadores a equipos.
- ✅ Bloqueado: meter jugadores de otra organización en su equipo, asignar entrenadores de otra organización, crear organizaciones, darse el rol `ADMINISTRADOR`, invitar en otra organización.
- ✅ Invita entrenador, tutor y jugador (con ficha). Inscribe equipos en ligas abiertas (solo del mismo deporte; solo ligas privadas de su organización o abiertas).
- ✅ Gestiona (calendario/resultados) la liga que organiza **su** escuela, y no la de otra.

### 3.3 Organizador de ligas (escuela)
- ✅ Ve su liga, calendario completo (15 encuentros) y clasificación; solo fichas de su organización.
- ✅ Crea ligas en su organización, **no** en otra («sin permiso»); genera calendario; corrige resultados ya registrados.
- ✅ No puede crear organizaciones/jugadores/equipos, ni invitar, ni ver usuarios o invitaciones.

### 3.4 Organizador de ayuntamiento
- ✅ Área titulada «Ayuntamiento»; flujo completo: crear liga municipal de pádel → abrir inscripción → dos escuelas inscriben equipos → generar calendario (1 encuentro) → estado `en_curso`.
- ✅ Una escuela no puede inscribir equipos de tenis en pádel ni equipos de otra escuela.
- ✅ **Privacidad:** el ayuntamiento no ve fichas ni plantillas de las escuelas.

### 3.5 Entrenador
- ✅ Área *Mis equipos / Próxima jornada*; ve sus equipos, su plantilla y la clasificación/calendario de la liga.
- ✅ Registra resultado de un encuentro **de su equipo** (puntúa y clasifica); una vez registrado solo la organización lo corrige.
- ✅ Registra incomparecencia (victoria 3-0 para el rival).
- ✅ Bloqueado: resultados de encuentros ajenos, alinear jugadores que no son de su equipo, crear equipos/jugadores, invitar, generar calendario, crear ligas, ver usuarios/invitaciones.

### 3.6 Tutor
- ✅ Una única ficha (su tutelado), equipo del tutelado con rol «tutor», clasificación de la liga.
- ✅ Solo lectura: no modifica la ficha, ni invita, ni inscribe, ni registra resultados.
- ✅ Ve el nombre completo de su tutelado y «Nombre I.» del resto en los partidos.

### 3.7 Jugador (alumno)
- ✅ Ficha propia (nivel, mano dominante), su equipo y la clasificación.
- ✅ Totalmente de solo lectura (fichas, resultados, invitaciones, ligas, calendario).

### 3.8 Transversal
- ✅ Todas las tablas de `public` tienen RLS activada.
- ✅ Usuario autenticado sin rol: no ve nada y no puede escribir.
- ✅ Anónimo (con permisos por defecto de Supabase): no lee nada y las RPC rechazan con «sin permiso»; las vistas `v_*` devuelven «permission denied».
- ✅ Nadie puede auto-asignarse roles ni crear invitaciones por la tabla.
- ✅ UI: 6 roles × móvil (390 px) y escritorio (1366 px), más 320 px: sin excepciones ni desbordes; cada rol ve solo sus secciones. Persona con varios roles: menú lateral con todas sus áreas y cambio entre ellas.
- ✅ Lógica de competición: calendario con 5 equipos (impar, un descanso por equipo), doble vuelta con localía invertida, clasificación coherente (3/1/0 puntos), no se regenera con resultados, la liga se cierra sola al jugarse el último encuentro.

## 4. Hallazgos (ordenados por gravedad)

Se reproducen con `cd supabase/tests && node --test hallazgos.check.js` (cada test afirma el comportamiento deseable; los que fallan son hallazgos).

### Media — ✅ CORREGIDO en 0003
**H2/H3 · Un usuario puede cambiar su propio correo en `public.usuario` y capturar una invitación ajena.**
La política `usuario_edita_su_perfil` permite actualizar cualquier columna, incluido `email`. `invitar_usuario` busca al usuario por ese campo y, si existe, asigna el rol al instante. Reproducido: un alumno puso `victima@x.es` como email; cuando el administrador invitó a esa dirección como entrenador, **el alumno recibió el rol ENTRENADOR**. Requiere conocer el correo antes de la invitación (probabilidad baja, impacto: acceso a un rol).
*Corrección sugerida:* `revoke update on public.usuario from authenticated; grant update (nombre, apellidos, telefono) on public.usuario to authenticated;` y buscar el usuario en `auth.users` (no en la copia editable).

### Media-baja — ✅ CORREGIDO en 0003
**H1 · Un organizador puede inscribir cualquier equipo por inserción directa.** `insc_ins` solo exige `gestiona_comp`; se salta las reglas de `inscribir_equipo` (liga privada, misma organización). Reproducido en liga de tipo `ESCUELA` con un equipo de otra escuela. Necesita el UUID del equipo, pero la otra escuela pasaría a ver la liga y su equipo aparecería en la clasificación.
*Corrección:* quitar el `INSERT` directo (la RPC es `security definer` y seguiría funcionando) o exigir `admin_org(org_de_equipo(equipo_id))` / reglas de tipo en la política.

### Baja
- **H4 · Campos estructurales editables:** el organizador puede mover su competición a otra `organizacion_id` por `UPDATE` directo (también `organizador_id`, `tipo`, `deporte`). *Corrección:* permisos por columna o trigger.
- **H5 · Marcadores sin validar:** se acepta un set 99-0; solo se rechaza el empate y los negativos. Tampoco hay límite de sets por partido. *Corrección:* `check` o validación en `escribir_resultado`.
- **H6 · Resultado sin jugadores puntúa:** un partido con sets pero sin jugadores asignados cuenta. Puede ser intencionado (los jugadores son opcionales); confirmar con negocio.
- **H7/H8 · Errores técnicos en la API:** jugador repetido en un partido → `duplicate key…`; borrar un jugador que ya jugó → violación de clave foránea. La app ya los traduce a mensajes genéricos y no tiene botón de borrar jugador, así que solo afecta a llamadas directas.
- **H9 · Invitación `JUGADOR` sin ficha** posible por API (la UI siempre exige elegir persona).
- **H10 · Invitaciones sin caducidad:** quedan pendientes indefinidamente y se aplican a quien se registre con ese correo; es más delicado si el proyecto Supabase no obliga a confirmar el correo (no verificable aquí).
- **H12 · `perfil` distingue mayúsculas:** `Escuela` da `PERFIL_INVALIDO`. Irrelevante si la landing envía minúsculas (no se probó la landing).

### Observaciones de diseño (no son fallos)
- **Plantillas visibles para toda la organización.** `v_jugadores_equipo` usa `es_miembro(org)`: un jugador o tutor ve nombre y apellidos de todos los jugadores de **todos** los equipos de su escuela (en el seed, 9 para la alumna). El README solo protege los datos frente a *otras* organizaciones. Conviene decidir si los menores deben verse entre sí.
- Un administrador de escuela puede asignar un rol a una cuenta ya existente (conociendo su correo) sin que la persona acepte.
- `publicarLiga` y `editarLiga` filtran por `estado = 'BORRADOR'` en el `UPDATE`; si no actualiza ninguna fila no hay error y la app mostraría «Liga publicada». Detectado leyendo el código; no reproducido en ejecución.
- Defensa en profundidad: las migraciones hacen `revoke … from public` en las RPC, pero Supabase concede `execute` explícito a `anon`; hoy es inocuo (las RPC rechazan con `sin permiso`), aunque convendría `revoke … from anon`.

## 5. Cómo repetir las pruebas

```powershell
flutter analyze
flutter test
cd supabase/tests; npm install; npm test                  # 78 tests (21 + 57)
node --test hallazgos.check.js                             # exploratorios: 8 fallos = hallazgos menores abiertos
```

## 6. Ficheros añadidos

- `test/roles_ui_test.dart` — 16 tests de UI por rol.
- `supabase/tests/roles.test.js` — 57 tests de permisos por rol sobre el seed (incluye regresión de 0003).
- `supabase/tests/hallazgos.check.js` — 17 pruebas exploratorias (8 hallazgos abiertos).
- `INFORME_PRUEBAS_ROLES.md` — este informe.
- `supabase/migrations/0003_endurecer_permisos.sql` — corrección de H1 y H2/H3 (también añadida a `supabase/aplicar_todo.sql` y al README).

## 7. Correcciones aplicadas

| Hallazgo | Cambio | Verificación |
|---|---|---|
| H2/H3 correo editable | `revoke update` sobre `usuario` y `grant update (nombre, apellidos, telefono)` | un usuario sigue editando nombre/teléfono; cambiar `email` da «permission denied»; la invitación ya no se captura |
| H1 inscripción directa | se elimina la política `insc_ins`; solo se inscribe con `inscribir_equipo()` | el `INSERT` directo falla por RLS; la RPC sigue funcionando para el flujo legítimo |

**Pendiente de aplicar:** la migración no se ha subido a Supabase (`scripts/supabase.sh simular` y luego `subir`). La app Flutter no usa ninguna de las dos vías cerradas, así que no requiere cambios. H4–H12 siguen abiertos (gravedad baja).
