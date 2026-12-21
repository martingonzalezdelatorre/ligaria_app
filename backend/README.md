# Backend Ligaria (.NET 10 + EF Core + SQL Server)

Cada app tiene su carpeta `<app>/dotnet/` con su API .NET. Son dos backends independientes, cada uno con sus capas Domain / Application / Infraestructure / API:

| App | Carpeta | Base de datos | Variable de conexión (EF) |
|---|---|---|---|
| LigariaIA | `ligariaia/dotnet/` | `LigariaIA` | `LIGARIA_IA_CONNECTION` |
| Ligaria Friends | `friends/dotnet/` | `Ligaria_Friends` | `LIGARIA_FRIENDS_CONNECTION` |

## Configuración (nada de esto va en el repositorio)

| Clave | Desarrollo | Producción |
|---|---|---|
| `ConnectionStrings__LigariaIA` / `__LigariaFriends` | user-secrets o variable | variable de entorno |
| `Jwt__Key` (≥ 32 caracteres) | opcional: se genera una clave efímera al arrancar | **obligatoria**; sin ella la API no arranca |
| `Reset__FamiliasUrl`, `Reset__RegistroUrl` | opcionales (enlaces a localhost si se sirve la landing en local) | páginas de la web a las que apuntan los correos de invitación de familias y del resto de roles; reciben `?email=…&token=…` |
| `Reset__UrlBase`, `Reset__From`, `Reset__SmtpHost/Port/User/Password/Ssl` | `Reset:LogLinks=true` escribe el enlace en el log | obligatorias para enviar el correo de recuperación |

Los `appsettings.json` de ambas APIs **no llevan servidor ni credenciales**: `ConnectionStrings` va vacía y se rellena en cada entorno con
`dotnet user-secrets set "ConnectionStrings:LigariaIA" "<cadena>"` (en Friends, `ConnectionStrings:LigariaFriends`) o con la variable de
entorno `ConnectionStrings__LigariaIA` / `ConnectionStrings__LigariaFriends`. Sin ella la API no puede acceder a la base de datos.
Los valores de `Reset` del repositorio son los de producción previstos (`app-escuelas.ligaria.es`, `app-friends.ligaria.es`, `api-friends.ligaria.es`);
si tus dominios son otros, sobrescríbelos por variable de entorno.

Generar una clave: `[Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(48))`

## Migraciones

```powershell
$env:LIGARIA_IA_CONNECTION = "<cadena>"
dotnet ef migrations add <Nombre> --context LigariaIaDbContext --project src/IberiaTechnology.Ligariaia.Services.Infraestructure --startup-project src/IberiaTechnology.Ligariaia.Services.Infraestructure --output-dir Migrations/LigariaIa
dotnet ef database update --context LigariaIaDbContext --project src/IberiaTechnology.Ligariaia.Services.Infraestructure --startup-project src/IberiaTechnology.Ligariaia.Services.Infraestructure
```
(Friends: `LigariaFriendsDbContext`, `IberiaTechnology.LigariaFriends.Services.Infraestructure`, `Migrations/LigariaFriends`.)

## Autenticación (tabla `usuario`)

`POST api/auth/login | registro | solicitar-reset | restablecer-password`, `GET api/auth/me`, `POST api/auth/cambiar-password`.

### Importar usuarios de Supabase
Los hashes bcrypt de Supabase se aceptan tal cual y se convierten a PBKDF2 en el primer login correcto:

```sql
-- En Supabase: exportar a CSV
select u.id, u.email, a.encrypted_password as password_hash, u.nombre, u.apellidos, u.telefono
from public.usuario u join auth.users a on a.id = u.id;
```
Cargar en `usuario` con `password_hash`, `activo = 1`, `intentos_fallidos = 0`, `created_at` y `updated_at`.
Quien no tenga hash puede fijar contraseña con `solicitar-reset` / `restablecer-password`.

## Endpoints públicos y límites

`POST api/auth/registro`, `POST api/auth/solicitar-reset` y `POST api/publico/solicitudes-presentacion` (Ligaria IA) son anónimos
y tienen un límite de 30 peticiones por minuto y por IP (política `publico` en `Program.cs`); detrás de un proxy inverso
hay que configurar los encabezados reenviados, o todas las peticiones compartirán IP. La solicitud de presentación
admite además 3 por correo y día y 100 por hora en total (429 `DEMASIADAS_SOLICITUDES`).
Las webs estáticas llaman a estos endpoints desde otro dominio: ponlo en `Cors:Origins` (separados por comas).

## Suscripciones (Ligaria IA)

Cada organización tiene un plan (`organizacion.plan`): `PRUEBA` (30 días desde el alta, sin tarjeta), `MENSUAL` (29,90 €), `ANUAL` (299 €), `FUNDADOR` (19,90 €, cupo de 10) o `EXENTO` (sin límite). El estado sale de las fechas: `EXENTA`, `PRUEBA`, `ACTIVA` o `CADUCADA`.

- **Solo lectura al caducar**: un middleware (`SuscripcionMiddleware`) responde `402` con `type: SUSCRIPCION_CADUCADA` a las escrituras (POST/PUT/PATCH/DELETE) de los usuarios de una organización caducada. Si la ruta lleva `/api/organizaciones/{id}/…` cuenta esa organización; si no, se bloquea solo cuando **todas** las del usuario están caducadas. El administrador de la plataforma nunca se bloquea. No se bloquean nunca: `/api/auth`, notificaciones, `/api/publico`, `mi-cuenta`, `mi-perfil`, consentimientos, borrado de datos y firma de textos legales (ver `ReglasSuscripcion`).
- **Migración `Suscripciones`**: las organizaciones que ya existen pasan a `EXENTO` para no bloquear a nadie; hay que ponerles su plan desde la gestión de suscripciones. Las altas nuevas (web o administrador) empiezan en `PRUEBA`.
- **Sin pasarela de pago**: los cobros se registran a mano (`POST api/admin/organizaciones/{id}/pagos`), lo que amplía el periodo pagado; el cupo de fundadores lo controla el servidor.

| Endpoint | Quién | Para qué |
|---|---|---|
| `GET api/suscripcion/mia` | cualquier usuario | estado de sus organizaciones (aviso de prueba / solo lectura) |
| `GET api/admin/suscripciones` | ADMINISTRADOR | todas las organizaciones con plan, estado y fundadores usados |
| `PUT api/admin/organizaciones/{id}/suscripcion` | ADMINISTRADOR | cambiar plan y fechas |
| `POST / GET api/admin/organizaciones/{id}/pagos` | ADMINISTRADOR | registrar y listar pagos |

## Invitaciones y verificación del correo

El token de invitación (HMAC del correo con `Jwt:Key`) no se guarda en base de datos: se recalcula al reenviar el correo y al
validar el alta. **Cambiar `Jwt:Key` invalida los enlaces de invitación ya enviados** (habría que reinvitar).
Límite conocido: las cuentas nuevas no verifican su correo. Quien se registra con un correo ajeno *antes* de que lo inviten puede
recibir luego la invitación en esa cuenta, porque si el correo ya existe la invitación se aplica al instante.
