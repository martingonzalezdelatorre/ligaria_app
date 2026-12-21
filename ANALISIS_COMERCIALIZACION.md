# Ligaria · Análisis de aplicaciones y hoja de ruta a comercialización

Fecha: 2026-12-21 · Rama `migracion_sql_server` · Análisis del monorepo completo.

Qué se ha hecho: leer estructura, READMEs y configuración, contar código, y **ejecutar** los tests de backend (.NET) y Flutter.
Qué **no** se ha hecho: arrancar las apps contra una base de datos, compilar las webs Vue (no tienen `node_modules`), ni auditar a fondo la calidad del código.

---

## 1. Mapa del producto

```
LIGARIA (marca paraguas · ligaria.es)
│
├── LIGARIA ESCUELAS  ← producto B2B, el más avanzado
│   ├── App Flutter  ............ apps/ligariaia        (57k líneas Dart)
│   ├── App Vue 3 (réplica) ..... apps/vue              (3,8k líneas)
│   ├── API .NET 10 + SQL Server  backend/ligariaia     (7,5k líneas · 109 endpoints)
│   └── Web comercial ........... landing/              (escuelas.ligaria.es)
│
├── LIGARIA FRIENDS   ← producto B2C + comercios
│   ├── App Flutter  ............ apps/ligaria_friends  (27,7k líneas Dart)
│   ├── Web Clubes (Vue 3) ...... apps/clubes           (1,4k líneas)
│   ├── API .NET 10 + SQL Server  backend/friends       (5,9k líneas · 101 endpoints)
│   └── Web comercial ........... landing_friends/      (friends.ligaria.es)
│
├── Compartido: packages/ligaria_ui · packages/ligaria_notificaciones
├── Web paraguas ................ landing_ligaria/      (www.ligaria.es)
└── Material: promo/ (capturas, guion de vídeo) · branding/ (firmas de correo)
```

---

## 2. Ficha de cada aplicación

### 2.1 Ligaria Escuelas — app Flutter (`apps/ligariaia`)
| | |
|---|---|
| **Para quién** | Escuelas/academias, ayuntamientos y organizadores de ligas de tenis y pádel (menores y familias incluidos) |
| **Alcance** | 6 roles (superadmin, admin escuela, organizador, entrenador, jugador, tutor). Ligas entre escuelas con varios formatos y eliminatoria, calendario de entrenos y partidos, convocatorias, resultados con corrección, clasificación, importación de jugadores (Excel/CSV), exportación `.ics`/CSV, consentimiento del tutor, textos legales con firma, RGPD (exportar y borrar datos), 6 idiomas, notificaciones |
| **Calidad medida** | 266 tests, **todos OK**. `flutter analyze`: 0 errores, 126 avisos `info` (casi todos por APIs de Flutter marcadas como obsoletas) |
| **Madurez** | **Funcionalmente casi completa.** Es el candidato a vender primero |
| **Faltan** | Notificaciones push reales (hoy consulta periódica + aviso local), firma de release Android (usa la firma `debug`), versión `0.1.0+1`, publicación en tiendas |

### 2.2 Ligaria Escuelas — versión Vue (`apps/vue`)
| | |
|---|---|
| **Qué es** | Recreación web de la app Flutter sobre la misma API (Vue 3.5 + Vite + TS + Pinia), multidioma |
| **Cobertura** | Casi toda la de Flutter; README declara pendiente solo push del sistema |
| **Calidad** | **Sin tests.** No verificado el build (faltan dependencias instaladas) |
| **Riesgo** | Es un **segundo front-end del mismo producto**: doble mantenimiento. Decidir cuál es el canónico |

### 2.3 Ligaria Friends — app Flutter (`apps/ligaria_friends`)
| | |
|---|---|
| **Para quién** | Grupos de amigos (tenis, pádel, pickleball), y tiendas/clubes como segundo tipo de cuenta |
| **Alcance** | Grupos con código de invitación, amistosos, ligas con calendario, ranking global opt-in, estadísticas por jugador, tanteador por voz y marcador en vivo, mensajes, amigos, tienda (productos y pedidos), reservas de pista, modo demo sin API |
| **Calidad medida** | 93 tests, **todos OK**. `flutter analyze`: 0 errores, 53 avisos `info` |
| **Madurez** | Producto funcional pero **sin modelo de negocio definido** (ver §4) |
| **Faltan** | Push, firma de release Android, decidir propuesta de valor y monetización |

### 2.4 Ligaria Clubes (`apps/clubes`)
| | |
|---|---|
| **Qué es** | Web Vue para que un club publique pistas, horarios, excepciones y vea reservas (usa la API de Friends) |
| **Calidad** | Muy reciente (último commit), 1,4k líneas, **sin tests** ni build verificado |
| **Potencial** | Es la semilla de un **producto de reservas de pistas**, el más cercano a ingresos recurrentes por club en Friends |

### 2.5 API Ligaria IA (`backend/ligariaia`)
- .NET 10, capas Domain/Application/Infraestructure/API, EF Core + SQL Server, JWT, correo SMTP con cola (`EnvioEmailsWorker`), límite de peticiones en endpoints públicos, CORS configurable, comando `crear-admin`.
- 127 tests, **todos OK**. 109 endpoints.
- Migrada recientemente desde Supabase (RLS → servicios C#).

### 2.6 API Ligaria Friends (`backend/friends`)
- Misma arquitectura. 97 tests **OK**. 101 endpoints. Verificación de correo al registrarse (Ligaria IA no la tiene).
- **Su `appsettings.json` es JSON inválido** (ver §3, bloqueante B1).

### 2.7 Paquetes compartidos
- `ligaria_ui`: tema, widgets y animaciones. `ligaria_notificaciones`: bandeja y avisos **locales, sin Firebase**.

### 2.8 Webs públicas
| Web | Estado |
|---|---|
| `landing/` (Escuelas) | La más completa: 5 páginas SEO por segmento, tarifas, FAQ, legales (privacidad, términos, cookies, **contrato de encargado**), `llms.txt`, sitemap |
| `landing_friends/` | Hecha, pero se presenta como «próximamente» y tiene `en-construccion.html`; `apiUrl` vacía |
| `landing_ligaria/` | Hub de marca, simple y correcta |

---

## 3. Bloqueantes para vender (hay que resolverlos sí o sí)

| # | Bloqueante | Detalle | Esfuerzo |
|---|---|---|---|
| **B1** ✅ resuelto en Fase 0 | **API de Friends no arranca con su configuración** | `backend/friends/.../appsettings.json` es JSON inválido: falta una coma tras el bloque `Reset` (línea 13). Además trae `CAMBIAR-por-url…` sin sustituir | Minutos |
| **B2** 🟡 parcial (Fase 2) | **No existe cobro ni gestión de suscripción** | La landing anuncia 29,90 €/mes, 299 €/año y «Club fundador» a 19,90 €, con prueba de 30 días. En el backend **no hay** pasarela de pago, plan, fecha de fin de prueba ni límite de uso. Hoy cualquiera usa el producto gratis y para siempre | Alto |
| **B3** | **Las webs no están conectadas a la API en producción** | `landing/config.js` solo apunta a la API en `localhost`; en producción `apiUrl` está vacía y los formularios dicen «no configurado todavía». Igual en `landing_friends` | Bajo |
| **B4** | **Sin despliegue repetible** | No hay CI/CD, ni Dockerfile, ni scripts de publicación, ni backups documentados. Las URLs `api…`, `app-escuelas…`, `app-friends…` aparecen en la config pero no hay prueba de que estén desplegadas | Medio |
| **B5** | **Apps móviles sin firma de release** | Ambos Android usan `signingConfig = debug`; versión `0.1.0+1`; iOS sin evidencia de firma. Hoy solo se pueden publicar como web/PWA | Medio |
| **B6** | **Textos legales desactualizados** | La privacidad de Friends aún habla de «control de acceso por filas en la base de datos» (era Supabase). Los informes `INFORME_PRUEBAS_*` hablan de migraciones SQL de Supabase que ya no existen. Hay que revisar que todo lo prometido siga siendo cierto antes de captar clientes (especialmente con menores) | Bajo-medio |

## 4. Riesgos y deuda importantes (no bloquean el primer cliente, sí el crecimiento)

- **Seguridad de infraestructura**: la IP del servidor SQL (`82.223.18.41`) está en el repo en ambos `appsettings.json` y la cadena usa `TrustServerCertificate=True`. Conviene no exponer SQL Server a Internet, usar certificado válido y mover los datos de entorno fuera del repo.
- **Cuentas sin verificar en Ligaria IA** (límite ya documentado en `backend/README.md`): alguien puede registrarse con un correo ajeno antes de que lo inviten.
- **Notificaciones**: solo consulta periódica (30 s en Vue). Para familias y entrenadores esperar push es lo normal.
- **Dos front-ends de Escuelas** (Flutter y Vue) y dos de Friends (Flutter y Clubes) que evolucionan en paralelo.
- **Cobertura de pruebas desigual**: backend y Flutter bien; Vue y Clubes sin tests; no hay pruebas de integración contra SQL Server real (los tests de .NET corren en 3 s, lo que sugiere base en memoria) ni E2E.
- **Observabilidad**: no hay monitorización, registro estructurado ni alertas visibles.
- **Funciones a medias**: `landing/invitacion.html` (invitación a grupo por enlace) nunca se terminó; el directorio `supabase/tests` es un residuo.
- **Higiene del repo**: ficheros generados de plugins con cambios sin confirmar; carpetas `build/` y `.playwright-mcp/` en la raíz.
- **Soporte legal/comercial**: la privacidad de menores es el punto más sensible; el contrato de encargado existe, pero conviene revisión jurídica antes de firmar con ayuntamientos.

---

## 5. Priorización: qué terminar primero

| Prioridad | Producto | Por qué |
|---|---|---|
| **1** | **Ligaria Escuelas** (Flutter/web + API + landing) | Más completo y probado, propuesta clara, tarifas y legales ya redactados, cliente B2B que paga |
| **2** | **Ligaria Clubes + reservas** (sobre Friends) | Pocas piezas pendientes, ingreso recurrente por club, sinergia con Escuelas (mismos clubes) |
| **3** | **Ligaria Friends** (B2C) | Producto sólido pero sin monetización clara; útil como captación hacia clubes. Mantenerlo en «registro abierto» sin invertir más |
| — | Versión Vue de Escuelas | Decidir si sustituye a Flutter web o se congela |

## 6. Hoja de ruta propuesta

### Fase 0 · Higiene ✅ hecha el 2026-12-21 (sin commit)
> Hecho: ambos `appsettings.json` válidos y sin IP/credenciales (cadena de conexión vacía, se pone por user-secrets o variable de entorno); la API de Friends arranca; retirados `.playwright-mcp/` (ahora ignorado) y el residuo `supabase/`; README y informes históricos actualizados; `npm run build` pasa en `apps/vue` y `apps/clubes`. Pendiente de Fase 0: la IP del servidor sigue en el historial de git, y la privacidad de Friends aún cita el "control de acceso por filas".

- Corregir `appsettings.json` de Friends (B1) y dejar plantillas `appsettings.example.json`; sacar la IP y datos de entorno del repo.
- Limpiar ficheros generados/`build`/`.playwright-mcp` y el residuo `supabase/`.
- Actualizar o retirar los `INFORME_PRUEBAS_*` y el README (siguen hablando de Supabase).
- Instalar dependencias y comprobar que `npm run build` pasa en `apps/vue` y `apps/clubes`.

### Fase 1 · Poner Ligaria Escuelas en producción (2–3 semanas)
1. Despliegue: API en servidor/contenedor con HTTPS, SQL Server no expuesto públicamente, `Jwt__Key` y SMTP en variables, copias de seguridad, CORS con los dominios reales (B3, B4).
2. Pipeline CI: `dotnet test`, `flutter analyze/test`, `npm run build` en cada push.
3. Rellenar `apiUrl` en las landings y probar de extremo a extremo: alta → invitación por correo → liga → resultado → clasificación.
4. Verificación de correo en el alta (igual que Friends).
5. Revisión legal final de privacidad, términos, contrato de encargado y consentimiento de menores.

### Fase 2 · Cobro 🟡 hecha sin pasarela (2026-12-21, sin commit)
> Hecho: plan, prueba de 30 días sin tarjeta y estado por organización; solo lectura (HTTP 402) al caducar, respetando derechos RGPD; cupo de 10 fundadores en el servidor; registro manual de pagos; panel del superadmin y aviso en Flutter y Vue; migración EF `Suscripciones` (sin aplicar a ninguna base de datos); 60 tests nuevos (.NET 187, Flutter 275). **Pendiente**: pasarela de pago (decidido no usar por ahora), avisos por correo del fin de prueba, periodo de gracia por impago, fin automático del precio de fundador a los 12 meses, y las traducciones del panel del superadmin (solo español).

**Plan original:**
- Modelo de organización con **plan, fin de prueba y estado** en la base de datos; bloqueo suave al caducar la prueba.
- Pasarela de pago de suscripciones (Stripe u otra), facturación y gestión de baja; «Club fundador» con cupo de 10 controlado en servidor.
- Panel del superadmin: altas, pruebas en curso, impagos, solicitudes de presentación (ya existe el endpoint).

### Fase 3 · Producto listo para tiendas y escalar (3–4 semanas)
- Notificaciones push (FCM/APNs) en vez de consulta periódica.
- Firma de release, iconos/capturas, fichas de Google Play y App Store; versión 1.0.0. (O, si se decide PWA primero, reforzar la instalación como PWA.)
- Monitorización, registro estructurado y alertas.
- Pruebas de integración contra SQL Server real y un par de flujos E2E (el repo ya usa Playwright).

### Fase 4 · Clubes y Friends (después del primer cliente de pago)
- Decidir el negocio: ¿reservas de pistas con comisión/suscripción por club? ¿tienda? ¿solo captación?
- Cerrar Clubes (tests, pagos de reserva si procede) y abrir `landing_friends` quitando «próximamente».
- Actualizar la privacidad de Friends al estado real.

---

## 7. Decisiones que necesita el propietario del producto

1. ¿Flutter web o Vue como cliente web canónico de Escuelas?
2. ¿Se lanza primero como PWA o directamente en tiendas?
3. ¿Quién factura y con qué pasarela? ¿La prueba de 30 días exige tarjeta?
4. ¿Qué modelo de ingresos tiene Friends/Clubes?
5. ¿Dónde se alojan API y base de datos (hoy hay un servidor con IP fija) y quién se encarga de backups y soporte?

## 8. Resumen de resultados medidos hoy

| Pieza | Tests | Resultado |
|---|---|---|
| API Ligaria IA (.NET) | 127 | OK |
| API Friends (.NET) | 97 | OK |
| Ligaria IA (Flutter) | 266 | OK · 126 avisos `info` |
| Friends (Flutter) | 93 | OK · 53 avisos `info` |
| Vue Escuelas / Clubes | 0 | Sin tests, build sin verificar |
