> **Informe histórico (2026-12-02).** Se hizo cuando el backend era Supabase/PostgreSQL: las migraciones `00xx_*.sql`, las pruebas PGlite (`npm test`), las políticas RLS y los ficheros que cita ya no existen en el repositorio (siguen en el historial de git, p. ej. `git show c0885cc:...`). El backend actual es .NET + SQL Server y sus pruebas son `dotnet test`. Se conserva como referencia de qué reglas de negocio se verificaron por rol.

# Informe de pruebas — Ligaria Friends por roles

Fecha: 2026-12-02 · Rama: `monorepo` · Alcance: `apps/ligaria_friends` + `backend/friends/supabase` (migraciones 0001–0024)

## 1. Resumen ejecutivo

| Capa | Pruebas | Resultado |
|---|---|---|
| `flutter analyze` (Friends) | — | **Sin incidencias** |
| Tests Flutter existentes | 36 | **36 OK** |
| Tests Flutter nuevos (`roles_flujo_test.dart`, `borrado_partido_test.dart`) | 13 | **13 OK** |
| Tests SQL nuevos por rol (RLS + RPC, Postgres 17 real vía PGlite) | 179 | **179 OK · 0 fallos** |

**Conclusión (tras las correcciones 0025 y 0026):** la lógica de negocio por rol funciona correctamente y el aislamiento entre grupos, jugadores y tiendas es sólido. Se encontró **1 bug** (estadísticas de puntos que nunca se guardaban), **ya corregido en la migración 0025**, y **1 riesgo condicionado** a la configuración del proyecto Supabase (privilegios por defecto) que conviene verificar.

## 2. Roles de la aplicación

La app distingue dos tipos de cuenta (`perfil.tipo_cuenta`: `JUGADOR` / `TIENDA`) y, dentro de un grupo, un rol (`grupo_miembro.rol`: `ADMIN` / `MIEMBRO`) más la condición de creador (`grupo.creado_por`, «intocable»). Pruebas por rol:

| Rol | Fichero | Pruebas |
|---|---|---|
| Visitante sin sesión (`anon`) | `rol_anonimo.test.js` | 24 |
| Jugador registrado (sin grupo, amigos, social, ranking) | `rol_jugador.test.js` | 30 |
| Miembro de grupo | `rol_miembro.test.js` | 26 |
| Administrador y creador de grupo | `rol_admin_creador.test.js` | 26 |
| Cuenta Tienda / comprador / reservas | `rol_tienda.test.js` | 31 |
| Escenario «privilegios por defecto de Supabase» | `privilegios_supabase.test.js` | 9 |
| Recorrido de interfaz por rol (visitante, jugador, tienda) | `test/roles_flujo_test.dart` | 7 |
| Diálogo de autorización de borrado y aviso de confirmación automática (UI) | `test/borrado_partido_test.dart` | 5 |

## 3. Qué se ha verificado, por rol

**Visitante (anon).** No puede leer ninguna de las 14 tablas principales ni ejecutar ninguna de las RPC probadas (crear grupo, unirse, ranking, buscar, mensajes, pedidos, reservas…). Una petición sin `sub` en el JWT es rechazada con «Debes iniciar sesión». En la UI solo ve el login y los campos vacíos no dejan entrar.

**Jugador.** Perfil `JUGADOR` sin comercio; sin grupo no ve grupos, ligas ni perfiles ajenos. Crea grupos (queda ADMIN y creador); código de invitación válido sin importar mayúsculas/espacios; unirse es idempotente. Edita solo sus campos permitidos; **no puede cambiar `email` ni `tipo_cuenta`** (con las concesiones de columna actuales) ni editar perfiles ajenos. Amistosos: valida jugadores repetidos, mismo nº por lado, solo con amigos/compañeros; contacto unidireccional; validación completa de sets. Social: búsqueda opt-out, añadir amigo, WhatsApp solo si el dueño lo comparte, mensajes privados (no a uno mismo, vacíos ni >1000 car.), notificaciones y preferencias solo propias, el mensaje se entrega aunque se desactiven las notificaciones. Ranking global opt-in y solo con resultados confirmados por todos.

**Miembro.** Ve su grupo, compañeros, ligas, partidos y clasificación; no ve grupos ajenos. **No puede** editar/borrar el grupo, regenerar el código, cambiar roles, promoverse, expulsar, crear ligas, tocar participantes, generar calendario, añadir contactos al grupo ni escribir sets/confirmaciones directamente. Sí puede: cambiar fecha/lugar de su partido (no ganador ni participantes), registrar y confirmar el resultado de sus partidos (una sola vez), crear amistosos del grupo, publicar marcador en vivo como jugador, y salir del grupo. Un miembro que no juega no puede registrar, puntuar ni confirmar.

**Administrador.** Edita nombre/descripción; **no** puede reescribir `codigo_invitacion` ni `creado_por`; regenera el código (el viejo deja de valer); promueve/degrada/expulsa; añade amigos al grupo. Crea ligas (valida nombre, sets, fechas), inscribe jugadores (solo miembros, completos, una vez por liga), genera calendario correcto (n(n−1)/2 partidos, sin repetidos ni autopartidos), registra resultados y la clasificación suma bien los puntos. Sobre un grupo ajeno no tiene ningún poder.

**Creador.** Nadie (ni él) puede quitarle el rol ADMIN; otro admin no puede expulsarlo; puede expulsar a otros admins; el último administrador no puede salir ni degradarse; puede salir si queda otro admin.

**Tienda.** El alta crea perfil `TIENDA` y su comercio. Gestiona solo su catálogo (alta/edición/baja) y solo nombre/descripción/ciudad de su comercio (no `owner_id` ni `tipo`); no toca productos de otra tienda; ningún rol puede crear comercios/pistas por la API. Pedidos: precio y nombre se toman del servidor y no cambian si la tienda cambia el precio; cantidades 1–99; inserción directa denegada; el pedido solo lo ven comprador y tienda dueña (bandeja `pedidos_recibidos`); máquina de estados correcta (la tienda confirma/rechaza/entrega, el comprador solo cancela pendientes, estados cerrados inmutables); notificaciones a ambos lados; el histórico sobrevive al borrado del producto. Reservas: solo horas en punto futuras, sin dobles reservas, disponibilidad visible sin revelar quién reservó, cancelación solo de reservas futuras propias, aviso al dueño del club.

**Interfaz (modo demo).** Jugador: entra, ve su grupo, recorre Store y Ranking, abre grupo, Ajustes y Mensajes, cierra sesión. Tienda: ve solo Productos y Pedidos (nunca Grupos/Store/Ranking), cierra sesión y otra cuenta entra con su rol correcto. Contraseña de otra cuenta → error.

## 4. Hallazgos

### BUG-001 — `guardar_puntos` falla siempre (severidad media) · CORREGIDO en `0025_corregir_regex_puntos.sql`
`0021_estadisticas_partido.sql` valida con la expresión `'^[LV]{4,800}$'`. PostgreSQL limita las repeticiones de una expresión regular a **255** y lanza `invalid regular expression: invalid repetition count(s)` (reproducido en PostgreSQL 17.5). El código de la app (`amistosos_repositorio.dart:131`, `ligas_repositorio.dart:364`) **captura y descarta** el error, así que el partido se guarda pero **nunca se persisten los puntos**, y las estadísticas de puntos (puntos ganados/perdidos, partidos con puntos) quedan siempre a 0, sin ningún aviso.
**Corrección aplicada (pendiente de subir a Supabase con `scripts/supabase.sh subir`):** la migración 0025 sustituye la validación por `p_puntos ~ '^[LV]+$' and length(p_puntos) between 4 and 800` (y el `check` de la tabla `resultado_puntos` igual). Las pruebas de regresión (guardar, límites 4 y 800, formatos inválidos, borrado al cambiar el resultado, estadísticas) pasan.

### RIESGO-01 — Privilegios de tabla por defecto de Supabase (severidad media-alta si aplica) · CORREGIDO en `0026_privilegios_minimos.sql`
Las migraciones limitan escrituras con `grant update (columnas)`, pero nunca hacen `revoke` previo del privilegio de tabla. Si el proyecto Supabase concede por defecto `ALL` a `authenticated` en `public` (comportamiento habitual), esas restricciones de columna **no se aplican** y solo quedan las políticas RLS. Emulándolo (`privilegios_supabase.test.js`) fallan 5 comprobaciones:
- un jugador puede poner `tipo_cuenta = 'TIENDA'` (cambia su UI) y cambiar su `email` de perfil (el que ve la tienda en el pedido);
- un admin puede reescribir `grupo.creado_por` (anula la protección del «creador intocable») y `grupo_miembro.usuario_id` (**meter a cualquier usuario en un grupo sin código ni invitación**);
- un jugador puede alterar campos de sistema de su perfil (`created_at`).

**Corrección aplicada (pendiente de subir a Supabase):** la migración 0026 revoca todo a `anon`/`authenticated` sobre tablas y secuencias de `public`, cierra los default privileges futuros y vuelve a conceder exactamente lo que definían 0002–0022 (con `update` solo por columnas). Las 5 comprobaciones que fallaban en el escenario ahora devuelven `permission denied`, y la prueba `privilegios_minimos.test.js` demuestra que el resultado es idéntico con y sin privilegios por defecto. Es idempotente: se puede subir sin comprobar antes el estado real. Nota: desde ahora cada migración con tablas nuevas debe hacer su propio `grant`.

**Comprobación opcional en el proyecto real (antes/después de subir):**
```sql
select table_name, grantee, privilege_type from information_schema.role_table_grants
where table_schema='public' and grantee in ('anon','authenticated') and privilege_type in ('UPDATE','INSERT')
order by 1,2,3;
```
Tras subir 0026 no debe aparecer `INSERT`/`UPDATE` de tabla para `authenticated` salvo en liga, participante, participante_jugador, partido, producto y notificacion_preferencia, ni ningún privilegio para `anon`.

### Observaciones — las tres primeras ya resueltas (migraciones 0027, 0029 y 0028)
1. ~~Una cuenta TIENDA no estaba restringida en la API~~ → **0027**: las tiendas no pueden crear/unirse a grupos, crear amistosos, tener amigos ni enviar/recibir mensajes, no pueden buscar jugadores, no aparecen en la búsqueda y nadie puede tratar con ellas (WhatsApp incluido).
2. ~~El creador de un amistoso confirmado podía borrarlo~~ → **0029**: un partido con resultado (amistoso o de liga) solo se borra si **todos sus jugadores, de los dos equipos,** lo autorizan (`autorizar_borrado`); borrar una liga con partidos registrados tampoco se permite por separado; los demás jugadores reciben un **aviso** cuando alguien autoriza y cuando se borra (**0030**, tipo `borrado_partido`, configurable en Ajustes); y un resultado que algún jugador no confirma en **24 h** queda confirmado automáticamente (rankings, estadísticas y vista `v_confirmaciones.confirmado`).
3. ~~Cualquier admin podía eliminar el grupo~~ → **0028**: solo el creador (siendo admin del grupo) puede eliminarlo.
4. Tras salir de un grupo, un jugador sigue viendo los amistosos en los que participó (diseño correcto, pero conviene saberlo).
5. El dueño de la tienda ve el email del comprador (necesario para atender el pedido).
6. `backend/friends/supabase/seed.sql` está vacío, así que no hay datos de ejemplo para entornos de staging.

## 5. Limitaciones

- Las pruebas SQL se ejecutan en PGlite (PostgreSQL 17 real en WASM) con un emulador mínimo de Supabase Auth/Storage/Realtime; **no** prueban el proyecto Supabase desplegado, ni Edge Functions (`invitar`, `enviar-notificaciones`), ni el envío de emails, ni Realtime.
- La interfaz solo se ha recorrido en **modo demo** (datos en memoria): no se ha probado el login real contra Supabase ni los flujos de navegador/móvil reales, ni las notificaciones push.
- No se probó el rol «administrador de la plataforma» (`service_role`), que da de alta clubs/pistas desde fuera de la app.

## 6. Cómo ejecutar

```powershell
cd backend/friends/supabase/tests; npm install; npm test      # 179 pruebas SQL por rol
cd apps/ligaria_friends; flutter test                          # 49 pruebas Flutter
```

Ficheros nuevos: `backend/friends/supabase/tests/` y `apps/ligaria_friends/test/roles_flujo_test.dart`. Migraciones nuevas: `0025`–`0030` (no modifica migraciones anteriores ni código de la app). Efecto colateral de las herramientas de Flutter (`flutter analyze/test` ejecutó `pub get`): se regeneraron `pubspec.lock` y los `generated_plugin_registrant*` / `generated_plugins.cmake` de linux, macos y windows; no son parte de este trabajo y se pueden descartar con `git checkout`.
