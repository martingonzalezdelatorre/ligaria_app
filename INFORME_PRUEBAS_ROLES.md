# Informe de pruebas por rol — Ligaria Escuelas

Fecha: 2026-12-02 · Rama `main` (sobre el commit `4322144`, con cambios sin commitear) · Flutter 3.44.2 · PGlite (Postgres en WASM)

## 1. Resumen ejecutivo

Última ejecución completa (todo repetido desde cero el 2026-12-02):

| Área | Resultado |
|---|---|
| Análisis estático (`flutter analyze`) | **Sin incidencias** |
| Tests Flutter (`flutter test`, incluye 21 de UI por rol y Friends) | **63 / 63 OK** |
| Tests SQL (`npm test` en `supabase/tests`: RLS, seed, permisos por rol, regresión 0003, hallazgos H1–H12 ya corregidos, lógica de liga) | **102 / 102 OK** |
| **Nuevo** · Ligaria Friends en SQL (`supabase/tests/friends.check.js`) | 7 OK · **4 señalan un problema** (§4, F1–F4) |
| **Nuevo** · Ligaria Friends en UI (`test/roles_ui_test.dart`) | **5 / 5 OK** |
| Humo en navegador (build demo, `main_demo.dart`; probado en la 1.ª ronda) | Arranca, navega entre áreas, 0 errores de consola |

**Conclusión:** los seis roles de escuela/ayuntamiento funcionan como está diseñado y el aislamiento entre organizaciones es sólido; los hallazgos H1–H12 de la 1.ª ronda están corregidos en las migraciones 0003 y 0004 (con tests). **Ligaria Friends tiene un problema de producto importante:** el organizador de un grupo de amigos puede crear ligas pero **no puede crear equipos, jugadores ni invitar a nadie**, así que no puede montar su propia liga sin ayuda del administrador de la plataforma (F3/F4 en §4). Además, el servidor no valida el tipo de liga según el tipo de organización (F1/F2).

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

### 3.8 Ligaria Friends (organizador de un grupo de amigos)

Es el alta web con perfil `organizador`: crea una organización `GRUPO_AMIGOS` y da el rol `ORGANIZADOR_LIGAS`. No existe un rol propio de Friends.
- ✅ El alta crea el grupo (con nombre propio o «Ligas de <nombre>» si no se indica) y el rol correcto; la app muestra una única área «Organización» solo con ligas (móvil, escritorio y 320 px, sin errores).
- ✅ Crea una liga «Entre amigos» (en la app, único tipo ofrecido).
- ✅ Con equipos y jugadores ya creados en su grupo: abre inscripción, inscribe equipos, genera calendario, registra resultados y la clasificación es correcta (3-0, 3 puntos).
- ✅ **Aislamiento:** otro organizador de amigos y las escuelas no ven nada de su grupo; él no ve organizaciones, ligas ni fichas de otras; no puede gestionar la liga de otro grupo.
- ❌ **No puede crear equipos ni jugadores ni invitar** (F3, F4): los equipos de la liga tendría que crearlos el administrador de la plataforma «a mano».
- ❌ El servidor acepta que un grupo de amigos cree una liga `MUNICIPAL` o `ENTRE_ESCUELAS` (F1, F2).
- ⚠️ **Sin probar:** la web `landing_friends/` es solo una lista de espera (correo `mailto:` con dirección *placeholder* `hola@ligariafriends.app`; no hay `waitlistUrl`); no da de alta a nadie. El alta de organizador sale de `landing/` (opción «Organizador de liga»), no de la web Friends.

### 3.9 Transversal
- ✅ Todas las tablas de `public` tienen RLS activada.
- ✅ Usuario autenticado sin rol: no ve nada y no puede escribir.
- ✅ Anónimo (con permisos por defecto de Supabase): no lee nada y las RPC rechazan con «sin permiso»; las vistas `v_*` devuelven «permission denied».
- ✅ Nadie puede auto-asignarse roles ni crear invitaciones por la tabla.
- ✅ UI: 6 roles × móvil (390 px) y escritorio (1366 px), más 320 px: sin excepciones ni desbordes; cada rol ve solo sus secciones. Persona con varios roles: menú lateral con todas sus áreas y cambio entre ellas.
- ✅ Lógica de competición: calendario con 5 equipos (impar, un descanso por equipo), doble vuelta con localía invertida, clasificación coherente (3/1/0 puntos), no se regenera con resultados, la liga se cierra sola al jugarse el último encuentro.

## 4. Hallazgos (ordenados por gravedad)

### Abiertos — Ligaria Friends (2.ª ronda)
Se reproducen con `cd supabase/tests && node --test friends.check.js` (cada test afirma el comportamiento deseable; los 4 que fallan son los hallazgos).

**Alta · F3/F4 — El organizador de Friends no puede preparar su liga.** Sus permisos (`ORGANIZADOR_LIGAS`) solo cubren competiciones. Crear equipos (`equipo_mod`), jugadores (`jugador_mod`) e invitar (`invitar_usuario`) exigen `ADMIN_ESCUELAS` (`app.admin_org`). Reproducido: insertar un equipo da *row-level security*; invitar da «sin permiso para invitar». La app tampoco ofrece esas pantallas (solo `LigasTab`). Sin equipos no hay inscripciones ni calendario. *Decisión de producto necesaria:* (a) dar al organizador de `GRUPO_AMIGOS` también `ADMIN_ESCUELAS` en el alta web, o (b) hacer que `admin_org` incluya al organizador cuando la organización es `GRUPO_AMIGOS`, y en ambos casos añadir las pantallas de equipos/jugadores/invitar a su área.

**Media-baja · F1/F2 — El servidor no valida el tipo de liga según el tipo de organización.** `crear_competicion` solo comprueba `gestiona(org)`. Reproducido: un `GRUPO_AMIGOS` creó ligas `MUNICIPAL` y `ENTRE_ESCUELAS`, y una `ESCUELA` una `MUNICIPAL`. La app solo ofrece el tipo correcto (`tiposCompeticionDe`), pero por API se puede saltar; las ligas `MUNICIPAL`/`ENTRE_ESCUELAS` se muestran como abiertas a todas las escuelas, es decir, un grupo de amigos podría publicar ligas en el escaparate de las escuelas. *Corrección:* validar en `crear_competicion` que `p_tipo` es válido para `tipo` de la organización.

**Observación Friends — formato de encuentro fijo.** La app siempre genera encuentros de 2 individuales + 1 dobles (parámetros por defecto de `generar_calendario`; la app no los envía). Para una liga de pádel por parejas, habitual entre amigos, el formato no es configurable. Comprobar con negocio.

### Primera ronda (H1–H12) — corregidos
Se reproducían con `hallazgos.check.js`; ese fichero es ahora `supabase/tests/hallazgos.test.js` y todos sus tests pasan (la migración 0004 corrige H4–H12; el resumen de lo que decía cada uno se conserva abajo como histórico).

### Media — ✅ CORREGIDO en 0003
**H2/H3 · Un usuario puede cambiar su propio correo en `public.usuario` y capturar una invitación ajena.**
La política `usuario_edita_su_perfil` permite actualizar cualquier columna, incluido `email`. `invitar_usuario` busca al usuario por ese campo y, si existe, asigna el rol al instante. Reproducido: un alumno puso `victima@x.es` como email; cuando el administrador invitó a esa dirección como entrenador, **el alumno recibió el rol ENTRENADOR**. Requiere conocer el correo antes de la invitación (probabilidad baja, impacto: acceso a un rol).
*Corrección sugerida:* `revoke update on public.usuario from authenticated; grant update (nombre, apellidos, telefono) on public.usuario to authenticated;` y buscar el usuario en `auth.users` (no en la copia editable).

### Media-baja — ✅ CORREGIDO en 0003
**H1 · Un organizador puede inscribir cualquier equipo por inserción directa.** `insc_ins` solo exige `gestiona_comp`; se salta las reglas de `inscribir_equipo` (liga privada, misma organización). Reproducido en liga de tipo `ESCUELA` con un equipo de otra escuela. Necesita el UUID del equipo, pero la otra escuela pasaría a ver la liga y su equipo aparecería en la clasificación.
*Corrección:* quitar el `INSERT` directo (la RPC es `security definer` y seguiría funcionando) o exigir `admin_org(org_de_equipo(equipo_id))` / reglas de tipo en la política.

### Baja — ✅ corregidos en 0004 (histórico)
- **H4 · Campos estructurales editables:** el organizador puede mover su competición a otra `organizacion_id` por `UPDATE` directo (también `organizador_id`, `tipo`, `deporte`). *Corrección:* permisos por columna o trigger.
- **H5 · Marcadores sin validar:** se acepta un set 99-0; solo se rechaza el empate y los negativos. Tampoco hay límite de sets por partido. *Corrección:* `check` o validación en `escribir_resultado`.
- **H6 · Resultado sin jugadores puntúa:** un partido con sets pero sin jugadores asignados cuenta. Puede ser intencionado (los jugadores son opcionales); confirmar con negocio. **Resuelto en 0004:** cada partido con sets exige al menos un jugador asignado; basta un lado, porque el entrenador no puede leer la plantilla del rival (exigir ambos lados impedía registrar resultados y rompía los tests de la app).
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
flutter test                                               # 63 tests
cd supabase/tests; npm install; npm test                   # 102 tests
node --test friends.check.js                               # exploratorio Friends: 4 fallos = hallazgos abiertos F1–F4
```

## 6. Ficheros añadidos

- `test/roles_ui_test.dart` — tests de UI por rol (21, incluidos 5 de Friends).
- `supabase/tests/roles.test.js` — 64 tests de permisos por rol sobre el seed (incluye regresión de 0003 y 0004).
- `supabase/tests/hallazgos.test.js` — pruebas de los hallazgos H1–H12 y de lógica de liga, ya corregidos (entran en `npm test`).
- `supabase/tests/friends.check.js` — 11 pruebas de Ligaria Friends (4 hallazgos abiertos; no entra en `npm test` porque falla a propósito).
- `supabase/migrations/0004_robustez_datos.sql` — corrección de H4–H12 (también en `supabase/aplicar_todo.sql` y el README; **sin commitear**).
- `INFORME_PRUEBAS_ROLES.md` — este informe.
- `supabase/migrations/0003_endurecer_permisos.sql` — corrección de H1 y H2/H3 (también añadida a `supabase/aplicar_todo.sql` y al README).

## 7. Correcciones aplicadas

| Hallazgo | Cambio | Verificación |
|---|---|---|
| H2/H3 correo editable | `revoke update` sobre `usuario` y `grant update (nombre, apellidos, telefono)` | un usuario sigue editando nombre/teléfono; cambiar `email` da «permission denied»; la invitación ya no se captura |
| H1 inscripción directa | se elimina la política `insc_ins`; solo se inscribe con `inscribir_equipo()` | el `INSERT` directo falla por RLS; la RPC sigue funcionando para el flujo legítimo |

**Estado en Supabase:** la 0003 ya está subida. La **0004 está pendiente** de subir (`scripts/supabase.sh simular` y luego `subir`); añade la columna `invitacion.caduca_en` (las invitaciones pendientes caducan a los 30 días de aplicarla) y ya consta en `supabase/aplicar_todo.sql` y en el README. La app Flutter muestra mensajes para los nuevos errores de la 0004 y valida en el formulario de resultado «quién jugó» y el máximo de 30 juegos por set.

**Estado del repositorio:** al ejecutar `flutter test` se regeneran ficheros de plugins (`linux/`, `macos/`, `windows/…generated_plugin*`); son ruido y conviene descartarlos antes de hacer commit.
