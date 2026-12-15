# Ligaria

Plataforma de competiciones deportivas para escuelas, ayuntamientos y grupos de amigos (ligas de tenis y pádel).
Apps en **Flutter** (móvil y web) sobre una **API .NET 10** con **SQL Server**.

## Estructura

```
apps/ligariaia/            App Ligaria IA (core, data, features por rol)
apps/ligaria_friends/      App Ligaria Friends (mismo estilo, backend propio)
packages/ligaria_ui/       Tema, widgets y animaciones compartidos por ambas apps
packages/ligaria_notificaciones/   Bandeja y avisos locales compartidos
backend/ligariaia/dotnet/  API de Ligaria IA (Domain · Application · Infraestructure · API, más tests)
backend/friends/dotnet/    API de Ligaria Friends (misma estructura)
landing/ · landing_friends/  Webs públicas (ver «Pendiente» más abajo)
```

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

## Pendiente

Las webs de `landing/` y `landing_friends/` siguen llamando al proyecto Supabase antiguo (alta de escuelas y
familias, consulta de invitaciones, solicitud de presentación). Hay que migrarlas a la API .NET antes de
apagar ese proyecto.

## Historial

El SQL de Supabase (migraciones, RLS, funciones, seed y tests) se eliminó del repositorio. Sigue en el historial de
git, por ejemplo: `git show c0885cc:backend/ligariaia/supabase/migrations/0002_acceso_app.sql`.
