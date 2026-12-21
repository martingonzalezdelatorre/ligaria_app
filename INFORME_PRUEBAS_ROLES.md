> **Informe histórico (2026-12-02).** Se hizo cuando el backend era Supabase/PostgreSQL: las migraciones `00xx_*.sql`, las pruebas PGlite (`npm test`), las políticas RLS y los ficheros que cita ya no existen en el repositorio (siguen en el historial de git, p. ej. `git show c0885cc:...`). El backend actual es .NET + SQL Server y sus pruebas son `dotnet test`. Se conserva como referencia de qué reglas de negocio se verificaron por rol.

# Informe de pruebas de Ligaria IA por rol

Fecha: 2026-12-02 · Rama `monorepo` · App `apps/ligariaia` + backend `backend/ligariaia/supabase`

## 1. Resumen

| Capa | Herramienta | Total | OK | Fallos |
|---|---|---|---|---|
| Análisis estático | `flutter analyze` | – | – | 0 errores, 5 avisos (info) |
| Interfaz (widgets, por rol) | `flutter test` | 201 | 201 | 0 |
| Backend: suite existente (RLS, RPC) | `npm test` (PGlite) | 123 | 123 (122 antes de corregir D1) | 0 |
| Backend: matriz de permisos por rol (**nueva**) | `roles_matriz.test.js` | 30 | 30 | 0 |

**Veredicto:** los 6 roles funcionan y el aislamiento entre ellos es correcto en todas las comprobaciones que se han hecho. No hay fugas de datos entre escuelas ni escaladas de privilegio. Se encontraron **2 defectos reales** de validación de edad en el backend (gravedad baja o media). **Ambos están corregidos** en la migración `0027_mayoria_de_edad.sql`; el backend queda en 153/153.

## 2. Roles de la aplicación

| Rol en BD | Rol en app | Área que ve |
|---|---|---|
| `ADMINISTRADOR` | superadmin | Organizaciones y ligas de toda la plataforma |
| `ADMIN_ESCUELAS` | adminEscuela | Gestión de su escuela: personas, equipos, ligas, invitaciones |
| `ORGANIZADOR_LIGAS` | organizadorLiga (y co-organizador) | Ligas de su organización o ayuntamiento |
| `ENTRENADOR` | entrenador | Sus equipos, entrenos, convocatorias y resultados |
| `JUGADOR` | alumno | Su ficha, equipo y liga |
| `TUTOR` | tutor | Fichas de sus hijos (misma área «Mi liga» que el alumno) |

Una persona con varios roles ve varias áreas (`areasDe` en `features/home/home_page.dart`).

## 3. Resultados por rol

Cada fila combina los tests de interfaz (`test/*.dart`) y la matriz de permisos nueva (`[ROL] …`).

| Rol | Tests UI | Matriz de permisos | Qué se ha comprobado | Resultado |
|---|---|---|---|---|
| **Superadmin** | `superadmin_test` (4) | 3/3 | Ve todas las organizaciones y jugadores; crea organizaciones y ligas en cualquier organización | OK |
| **Admin de escuela** | `escuela_test` (20), `mejoras_admin_test` (26), `importar_jugadores_test` (15), `primeros_pasos_test` (10) | 5/5 | Solo ve su organización; crea jugadores y equipos en la suya y no en otra; no crea organizaciones; invita solo a su organización; no puede invitar como ADMINISTRADOR | OK |
| **Organizador de ligas** | `organizador_test` (39), `gestion_liga_test` (9), `cuadro_test` (7), `primeros_pasos_organizador_test` (11) | 6/6 | Crea ligas solo en su organización; la liga es invisible para otras escuelas; no da de alta jugadores ni equipos; abre inscripción, resuelve pendientes y genera calendario; el co-organizador no ve «Nueva liga» ni «Equipo» | OK |
| **Entrenador** | `entrenador_test` (8), `entrenador_huecos_test` (3), `convocatoria_test` (2) | 3/3 | Ve solo a los jugadores de sus equipos; no crea equipos, jugadores ni ligas; no modifica datos de otra escuela | OK |
| **Jugador** | `alumno_test` (13), `calendario_test` (6) | 3/3 | Ve su ficha y nada de otras escuelas; no crea ni modifica equipos, jugadores ni ligas; no puede sacarse de su equipo | OK |
| **Tutor** | `familia_test` (3), `categoria_edad_test` (2) | 6/6 | Ve solo a sus hijos; edita la ficha de su hijo y no la de otro menor; añade hijos menores; no crea ligas ni equipos | OK (D2 corregido) |
| **Sin rol** | `widget_test` (16: login, primer contacto) | 1/1 | No ve ninguna tabla y no puede escribir | OK |
| **Escalada de privilegios** | – | 3/3 | Ningún usuario puede asignarse un rol; un admin de escuela no puede cambiar ni borrar asignaciones ajenas; `anon` no puede ejecutar las RPC sensibles | OK |

Los tests del backend existentes (`acceso`, `gobierno`, `invitaciones`, `coorg_correo`, `entrenos`, `marcador`, `formatos`, `notificaciones`, etc.) cubren además los flujos de negocio: invitaciones por rol, registro de resultados con permisos, incomparecencia, cierre de liga, formatos de liga y eliminatoria, y notificaciones. Todos pasan salvo el caso D1.

## 4. Defectos encontrados

### D1 · Un menor al que le falta un día para los 18 se trata como mayor de edad (media-baja) — CORREGIDO

- **Prueba que falla:** `tutores_menores.test.js` → «cumplir 18 hoy ya es mayor de edad; faltando un día, no» (ya existía y estaba en rojo).
- **Causa:** el backend compara `age(current_date, fecha_nacimiento) >= interval '18 years'`. Postgres compara intervalos contando 1 mes = 30 días. Con la fecha de hoy, el día antes de cumplir 18 años `age()` devuelve `17 años 11 meses 30 días`, que es igual a `18 años` (216 meses × 30 días), así que se evalúa como mayor de edad. Se reproduce en las fechas en que el día del mes anterior da 30 días, como hoy.
- **Efecto:** durante ese día no se puede añadir un tutor a ese jugador. Y se le trata como adulto en `convocatorias` (0025:27) y en la ficha de familia (0024:90).
- **Dónde:** `0014_tutor_solo_menores.sql:18`, `0024_familia.sql:60, 65, 90`, `0025_convocatorias.sql:27`.
- **Corrección sugerida:** comparar fechas en lugar de intervalos: `nac <= current_date - interval '18 years'` (mayor de edad) y `nac > current_date - interval '18 years'` (menor).

### D2 · `anadir_hijo` permite a un tutor registrar a un mayor de edad como «hijo» (media-baja) — CORREGIDO

- **Prueba:** `roles_matriz.test.js` → «[TUTOR] no puede añadir como "hijo" a un mayor de edad» (marcada `todo`, no rompe la suite).
- **Causa:** `0013_tutor_anade_hijos.sql` solo valida que la fecha esté en los últimos 100 años. La regla de «solo menores» de 0014 se aplicó a `anadir_tutor` y `crear_jugador_con_tutores`, pero no a `anadir_hijo`. `editar_hijo` (0024) sí la aplica, así que la validación es incoherente.
- **Efecto:** un tutor puede crear en la escuela fichas de adultos (hasta 12) sin pasar por el administrador. No expone datos de terceros, pero ensucia los datos de la escuela y esquiva la regla de negocio.
- **Corrección sugerida:** añadir en `anadir_hijo` el mismo control de edad que `editar_hijo`. Cuando esté arreglado se puede quitar el `todo` del test.

## 5. Observaciones menores

- `flutter analyze`: 5 avisos de tipo info. `curly_braces_in_flow_control_structures` en `core/widgets.dart:288` y `cuenta_page.dart:22`; `use_build_context_synchronously` en `organizador/ligas_tab.dart:166, 177, 187`. Este último puede dar errores en ejecución si el widget se desmonta durante un `await`.
- Ruido en `widget_test.dart` («primer contacto»): se imprime `AsyncView error: type 'Null' is not a subtype of type 'Future<List<OrganizacionAdmin>>'`. El test pasa, pero un mock sin configurar devuelve `null`; conviene definir el stub.
- 26 paquetes tienen versiones más recientes incompatibles con las restricciones actuales (informativo).

## 6. Alcance y límites

- Las pruebas de permisos se ejecutan contra el **esquema real de Postgres** (migraciones 0001–0025 sobre PGlite) emulando `auth.uid()`; prueban RLS y RPC de verdad, pero no contra el proyecto Supabase desplegado.
- Los tests de interfaz usan repositorios simulados (mocktail). **No** se ha recorrido la app en un navegador con sesiones reales de cada rol, ni se ha probado `flutter build web`, ni las Edge Functions (`invitar-familia`, `enviar-notificaciones`), ni el envío real de correos y notificaciones.
- No se ha probado Ligaria Friends (`apps/ligaria_friends`), que queda fuera de la petición.

## 7. Cómo repetirlo

```powershell
cd apps/ligariaia ; flutter analyze ; flutter test
cd backend/ligariaia/supabase/tests ; npm install ; npm test
node --test --test-reporter=spec roles_matriz.test.js   # solo la matriz por rol
```

## 8. Correcciones aplicadas

Migración nueva `backend/ligariaia/supabase/migrations/0027_mayoria_de_edad.sql`:

- Función `app.es_mayor_de_edad(date)`: compara fechas (`nac <= current_date - interval '18 years'`) en lugar de intervalos. Soluciona **D1**.
- Se reemplazan por ella las comprobaciones de `anadir_tutor_int` (0014), `editar_hijo` y `borrar_hijo` (0024) y `puede_responder` (0025).
- `anadir_hijo` (0013) ahora rechaza a mayores de edad. Soluciona **D2**.

Tests: el test existente de D1 pasa; el `todo` de D2 pasó a test normal; se añadió un test de frontera (el día antes de los 18 sigue siendo menor, el día de los 18 ya no) para `anadir_hijo`, `editar_hijo` y `borrar_hijo`.

**Pendiente de tu parte:** la migración 0027 solo está en el repositorio. Hay que aplicarla en Supabase (`scripts/supabase.sh simular` y luego `subir`). `aplicar_todo.sql` está desactualizado (llega hasta la 0010) y no se ha tocado.
