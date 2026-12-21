# Ligaria

Plataforma de competiciones deportivas para escuelas, ayuntamientos y grupos de amigos (ligas de tenis y pádel).
Apps en **Flutter** (móvil y web) y **Vue 3** (web) sobre una **API .NET 10** con **SQL Server**.
Análisis del estado del producto y hoja de ruta a comercialización: [`ANALISIS_COMERCIALIZACION.md`](ANALISIS_COMERCIALIZACION.md).

## Estructura

```
apps/ligariaia/            App Ligaria IA / Escuelas, Flutter (core, data, features por rol)
apps/vue/                  Ligaria IA / Escuelas en Vue 3 (misma API; ver su README)
apps/ligaria_friends/      App Ligaria Friends, Flutter (mismo estilo, backend propio)
apps/clubes/               Web de clubes en Vue 3 para publicar pistas (usa la API de Friends)
packages/ligaria_ui/       Tema, widgets y animaciones compartidos por ambas apps
packages/ligaria_notificaciones/   Bandeja y avisos locales compartidos
backend/ligariaia/dotnet/  API de Ligaria IA (Domain · Application · Infraestructure · API, más tests)
backend/friends/dotnet/    API de Ligaria Friends (misma estructura)
landing/ · landing_friends/ · landing_ligaria/  Webs públicas estáticas (escuelas, friends y la web de marca)
```

Las webs Vue se comprueban con `npm install && npm run build` dentro de `apps/vue` y `apps/clubes`.

El detalle de los backends (configuración, migraciones EF, importación de usuarios) está en
[`backend/README.md`](backend/README.md).

## Tests

```bash
dotnet test backend/ligariaia/dotnet/tests/IberiaTechnology.Ligariaia.Services.Tests
dotnet test backend/friends/dotnet/tests/IberiaTechnology.LigariaFriends.Services.Tests
```

```bash
flutter pub get          # en la raíz: resuelve las dos apps y los paquetes
flutter analyze && flutter test     # dentro de cada app o paquete
```

## Puesta en marcha

**1. Base de datos y API** (ver `backend/README.md` para la configuración completa)

```powershell
$env:LIGARIA_IA_CONNECTION = "<cadena de conexión>"
cd backend/ligariaia/dotnet
dotnet ef database update --context LigariaIaDbContext --project src/IberiaTechnology.Ligariaia.Services.Infraestructure --startup-project src/IberiaTechnology.Ligariaia.Services.Infraestructure
cd src/IberiaTechnology.Ligariaia.Services.API && dotnet run        # http://localhost:5152
```

Friends es igual con `LIGARIA_FRIENDS_CONNECTION`, `LigariaFriendsDbContext` y el puerto 5153.

**2. Apps**

```bash
cd apps/ligariaia && flutter run -d chrome --dart-define=API_URL=http://localhost:5152
cd apps/ligaria_friends && flutter run -d chrome --dart-define=API_URL=http://localhost:5153
```

Sin `--dart-define` usan esos mismos puertos locales. `env.example.json` lista las variables
(`--dart-define-from-file=env.json`; `env.json` no se sube a git). Friends tiene además un modo demo
sin API: `--dart-define=MODO=demo`.

Publicar la web: `flutter build web --dart-define=API_URL=https://<tu-api>`.

## Registro de usuarios (Ligaria IA)

`POST api/auth/registro` con `{ email, password, nombre?, apellidos?, perfil?, entidad? }`.

**1. Autoservicio en la web** — solo estos tres perfiles; crea la organización y te hace su responsable:

| `perfil` | Crea organización | Rol |
|---|---|---|
| `escuela` | ESCUELA | ADMIN_ESCUELAS |
| `ayuntamiento` | AYUNTAMIENTO | ORGANIZADOR_LIGAS |
| `organizador` | GRUPO_AMIGOS (organizador independiente) | ORGANIZADOR_LIGAS |

`entidad` es el nombre de la escuela, ayuntamiento o liga: obligatorio en escuela y ayuntamiento, opcional en
organizador («Ligas de <nombre>»). Errores: `ESCUELA_EXISTE`, `ESCUELA_REQUERIDA`, `PERFIL_INVALIDO`.

**2. Por invitación** — entrenador, jugador, tutor (y más administradores u organizadores): quien administra la
organización invita desde la app. La persona se registra **sin `perfil`**, con el mismo correo, y recibe el rol
invitado (si ya tenía cuenta, se le asigna al instante). Sin invitación vigente el alta se rechaza con
`REGISTRO_SOLO_INVITACION`.

El correo de invitación lleva un enlace personal con `?email=…&token=…`. El `token` (`invitacionToken` en el registro) es un HMAC
del correo con la clave secreta de la API: demuestra que quien se registra es dueño de ese buzón. **Sin token válido el alta
no aplica ninguna invitación pendiente**, aunque el correo esté invitado. Lo envían las invitaciones de la escuela (entrenador,
jugador, tutor, administrador, organizador) y la de co-organizador de una liga cuando el correo aún no tiene cuenta; las familias
tienen además su botón de reenviar. Si el correo ya tiene cuenta, la invitación se aplica al momento y no hace falta token.

Ligaria Friends: el registro es abierto. Con `nombreTienda` se crea una cuenta de tienda (con su comercio);
sin él, una cuenta de jugador.

## Decisiones clave

- **Roles**: ADMINISTRADOR = superadmin de la plataforma; ADMIN_ESCUELAS administra su organización;
  ORGANIZADOR_LIGAS organiza ligas (escuela o ayuntamiento); ENTRENADOR, TUTOR y JUGADOR.
- **Autorización en la API**: lo que antes eran políticas RLS y funciones SQL son ahora servicios en C# que
  comprueban permisos en cada llamada (`Acceso` en Ligaria IA; reglas de grupo, partido y tienda en Friends).
- **Resultados**: el entrenador de uno de los equipos los registra una vez; la organización puede corregirlos.
  Incomparecencia = `NO_PRESENTADO` con victoria para el otro equipo.
- **Privacidad**: de otras organizaciones solo se muestra «Nombre I.» de los jugadores; el consentimiento del
  tutor, la exportación y el borrado de datos están en la API.
- **Cuentas de tienda (Friends)**: pueden reservar y pedir como clientes, pero no usan grupos, mensajes,
  amistosos ni ligas.

## Webs públicas (landing)

Son HTML/JS estático sin compilación. Cada `config.js` tiene `apiUrl` (URL de la API correspondiente, sin barra
final; vacía = los formularios dicen «no configurado todavía») y `appUrl`. **La API debe incluir el dominio de la web en
`Cors:Origins`.** Para probarlas en local: sirve la carpeta con cualquier servidor estático y pon `apiUrl` a
`http://localhost:5152` (Ligaria IA) o `http://localhost:5153` (Friends).

| Formulario | Endpoint |
|---|---|
| Alta de escuela / ayuntamiento / organizador (`landing/index.html`) | `POST api/auth/registro` |
| Alta de familias con invitación (`landing/familias.html`) | `POST api/auth/registro` (sin `perfil`, con `invitacionToken` del enlace) |
| Solicitar presentación (páginas por segmento) | `POST api/publico/solicitudes-presentacion` (las lee el ADMINISTRADOR en `GET api/admin/solicitudes-presentacion`) |
| Alta de Friends (`landing_friends`) | `POST api/auth/registro` de la API de Friends |

El alta ya no envía correo de confirmación: la API devuelve la sesión al instante y la web lleva a la app para entrar.
`landing/invitacion.html` (invitación a grupo por enlace) es una función que nunca llegó a terminarse: su RPC no existía
en la base de datos antigua y tampoco hay endpoint en .NET.

## Historial

El SQL de Supabase (migraciones, RLS, funciones, seed y tests) se eliminó del repositorio. Sigue en el historial de
git, por ejemplo: `git show c0885cc:backend/ligariaia/supabase/migrations/0002_acceso_app.sql`.
