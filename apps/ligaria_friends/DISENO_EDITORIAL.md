# Ligaria Friends — Diseño editorial (Variante 1: Community First)

Rediseño de la interfaz de Friends: minimalismo editorial, serif + sans, crema/verde con **terracota como único acento**.
Este documento recoge las decisiones técnicas y lo que queda pendiente.

## Qué hay

| Apartado | Pantalla | Código |
|---|---|---|
| Inicio | Community Discovery (editorial asimétrica; 2 columnas en escritorio) | `features/home` |
| Descubrir | Búsqueda, orden, filtros (panel inferior en móvil, columna lateral en escritorio) | `features/discover` |
| Partidos | «Hay partido», filtros, crear partido, detalle (abierto/confirmado/completo/cancelado) | `features/matches` |
| Amigos | «Tu comunidad»: amigos, recibidas, enviadas, sugerencias, estados vacíos | `features/friends` |
| Perfil | Perfil propio y perfil de otro jugador | `features/profile`, `features/players` |
| Avisos | Notificaciones de la comunidad | `features/notifications` |

Shell (cabecera + navegación inferior/lateral): `features/shell/comunidad_shell.dart`.

## Arquitectura

```
lib/
  core/
    theme/      Paleta, Tipo (tipografía) y LigariaTheme (Material 3 adaptado)
    widgets/    Componentes compartidos (ver abajo)
    routing/    Rutas: transición suave + reinyección de tema y scope
    l10n/       T: textos centralizados, preparados para migrar a .arb
    utils/      Formato (fechas/niveles en castellano), responsive (Bp, MarcoPagina)
  features/
    community/  domain (modelos, contrato de repositorio) · data (mock) · application (store, scope) · presentation (acciones, JugadorFila)
    home · discover · players · friends · matches · profile · notifications · shell
```

* **Capas**: `domain` (modelos puros) → `data` (repositorio) → `application` (`ComunidadStore`, `ChangeNotifier`) → `presentation` (widgets). Los widgets solo escuchan el store y llaman a sus acciones; no contienen lógica de negocio.
* **Estado centralizado** sin dependencias nuevas: `ComunidadStore` + `ComunidadScope` (`InheritedNotifier`). `Rutas.abrir` reinyecta scope y tema en cada ruta, porque el `Navigator` queda por encima.
* **Sin dependencias añadidas.** Solo se han incorporado las fuentes (DM Serif Display e Inter, licencia OFL) en `assets/fonts/`.
* **Componentes** (`core/widgets`): `AppHeader`, `BottomNavigation` (+ `SideNavigation`), `EditorialTitle`, `SearchField`, `SportSelector`, `LgFilterChip` (`FilterChip`), `PlayerRow`, `PlayerAvatar`, `PlayerProfileHeader`, `MatchRow`, `MatchDateIndicator`, `ActivityRow`, `SectionHeader`, `PrimaryButton`, `SecondaryButton`, `EmptyState`, `ErrorState`, `LoadingRows`, `FilterBottomSheet`, `NotificationIndicator`.

## Decisiones

* **Compatibilidad total con lo existente.** `JugadorShell` mantiene su firma (`main.dart` no cambia) y ahora monta el nuevo shell. Grupos y ligas, amistosos, marcador, Store, ranking, estadísticas, ajustes, mensajes y la bandeja de avisos reales siguen funcionando: se abren desde **Perfil** (`AccesoLegado`) con su pantalla y tema originales. No se tocan contratos de API ni repositorios.
* **`ligaria_ui` intacto.** Lo comparte la app de clubes, así que el tema editorial vive en la propia app y se aplica solo al nuevo shell y sus rutas. Las pantallas heredadas siguen con el tema oscuro actual.
* **Datos mock identificados.** No existe backend para descubrir jugadores, partidos abiertos o actividad de amigos. `MockComunidadRepositorio` (`features/community/data`) los simula en memoria detrás de `ComunidadRepositorio`; para conectar la API basta otra implementación de ese contrato.
* **Esquinas casi rectas** (2 px), sin sombras ni degradados. El estado se comunica con filetes, tipografía y color de la paleta. Terracota solo en: acción principal (Unirme/Publicar/Crear), disponibilidad, punto de notificación, plazas justas y «Cancelado».
* **Responsive**: móvil <720 (navegación inferior) · tablet/escritorio ≥720 (navegación lateral). Inicio, Descubrir y Partidos pasan a dos columnas al haber ancho útil (≥900 px de contenido). `MarcoPagina` limita el ancho y adapta márgenes.
* **Animaciones discretas**: transición fade+desplazamiento mínimo entre rutas, `AnimatedSwitcher` en listas y botones, indicador de navegación que se expande, esqueleto de carga con pulso suave.
* **i18n preparada**: todos los textos de las pantallas nuevas pasan por `core/l10n/textos.dart` (`T`) o `Formato`; hoy en castellano. Migrar a los `.arb` existentes es sustituir el cuerpo de cada clave.

## Pendiente / límites conocidos

* **Fotografías**: no hay fotos reales de jugadores ni de pistas en el repositorio y no se han inventado. `PlayerAvatar` acepta `fotoUrl`; sin ella muestra un monograma tipográfico (proporción 4:5, tonos de la paleta). Cuando haya imágenes reales (jugadores y pistas) solo hay que informar `Jugador.fotoUrl`.
* **Login, registro y flujo de Tienda** conservan el diseño oscuro anterior. Rediseñarlos con el mismo sistema es la siguiente tanda natural.
* Los textos nuevos aún no están en los `.arb` (ca, en, eu, fr, gl).
* «Enviar mensaje» e «Invitar a partido» son simulados (confirmación local); el chat real existente sigue en Perfil → Mensajes.
* Se ha verificado en Chrome (escritorio y móvil) y con tests; no se ha probado en dispositivos físicos.

## Pruebas

* `test/comunidad_test.dart`: lógica del store (amistad, filtros, orden, unirse/salir, crear partido) y flujos de interfaz en móvil y escritorio (navegación, filtros, añadir amigo, detalle y estados de partido, asistente de 5 pasos, perfil, error, avisos), comprobando que no hay desbordes de layout.
* `test/roles_flujo_test.dart` y `test/widget_test.dart` se han adaptado a la nueva navegación (las funciones heredadas se abren desde Perfil).

---

## Actualización: estilo «app» (sustituye a lo editorial)

Se retiró el lenguaje editorial manteniendo estructura, pantallas, estado y rutas:

- **Tipografía:** todo en Inter. `Tipo.titulo` ahora es sans en negrita (la serif DM Serif Display
  sigue declarada en `pubspec.yaml` pero ya no se usa; se puede eliminar). Sin cursivas.
- **Forma:** radio general 14 (`radioEditorial`), hojas inferiores de 24, chips en píldora.
- **Superficies:** jugadores, partidos, actividad y accesos del perfil son tarjetas blancas con borde fino
  (sin sombras ni degradados). Los encabezados de sección son títulos en negrita, sin filete.
- **Avatares:** circulares; el punto de disponibilidad es verde, no terracota.
- **Navegación:** barra inferior con icono sobre «píldora» rellena al activarse; lateral con fondo relleno.
- La paleta (terracota como único acento) no cambia.
