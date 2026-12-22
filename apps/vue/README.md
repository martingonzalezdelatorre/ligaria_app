# Ligaria IA · versión Vue

Recreación de la app Flutter `apps/ligariaia` con **Vue 3.5 + Vite 8 + TypeScript + Pinia + Vue Router**.
Usa la misma API .NET (`backend/ligariaia`) y un diseño claro en azul, a juego con la web de clubes, sin librerías de UI.

## Arrancar

```powershell
cd apps/vue
npm install
copy .env.example .env   # opcional: VITE_API_URL (por defecto http://localhost:5152)
npm run dev              # http://localhost:5173
npm run build            # typecheck (vue-tsc) + build de producción
```

## Estructura

| Ruta | Contenido |
|---|---|
| `src/api/` | Cliente HTTP con JWT (`client.ts`), tipos y todos los endpoints (`index.ts`) |
| `src/lib/dominio.ts` | Reglas de negocio: categorías, marcador, rondas, agrupación de encuentros, fechas |
| `src/stores/` | Pinia: sesión/áreas por rol (`auth`), toasts y confirmaciones (`ui`) |
| `src/layouts/ShellLayout.vue` | Menú lateral por áreas, campana de notificaciones, responsive |
| `src/components/` | Modal, pestañas, estados, y `liga/` (calendario, clasificación, resultados, convocatorias) |
| `src/areas/` | Familia · Entrenador · Escuela · Organizador · Administración · Plataforma |
| `src/views/` | Login, recuperar/nueva contraseña, cuenta, tutorial, detalle de partido |

## Cobertura respecto a Flutter

Incluido: login y recuperación de contraseña, áreas por rol, liga (mi equipo, calendario/cuadro, resultados,
clasificación), calendario mensual con entrenos y convocatorias, ficha y consentimientos, firma de textos legales,
entrenador (equipos, próxima jornada, entrenos), escuela (usuarios, jugadores y tutores, equipos, inscripciones,
invitaciones), organizador (crear/gestionar ligas, categorías, desempate, calendario, eliminatoria/playoff,
co-organizadores), textos legales, plataforma, cuenta (perfil, organización, notificaciones, contraseña, RGPD).

Multidioma (es, en, ca, eu, fr, gl): el texto de la interfaz está escrito en español y `src/i18n` lo traduce al vuelo
(selector de idioma en el login y en el menú). Las traducciones salen de los `.arb` de Flutter (`locales/`) más `extra*.json`
para las pantallas nuevas; un texto sin traducción se queda en español. Importación masiva de jugadores desde
Excel/CSV en Escuela → Jugadores y tutores → Importar.

Pendiente respecto a Flutter: notificaciones push del sistema (aquí se consultan cada 30 s y salen como aviso en la app).
