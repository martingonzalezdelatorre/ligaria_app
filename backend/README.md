# Backend Ligaria (.NET 10 + EF Core + SQL Server)

Cada app tiene su carpeta `<app>/` con `dotnet/` (API .NET, sustituye a Supabase) y `supabase/` (legado hasta completar la migración). Dos backends independientes, cada uno con sus capas Domain / Application / Infraestructure / API:

| App | Carpeta | Base de datos | Variable de conexión (EF) |
|---|---|---|---|
| LigariaIA | `ligariaia/dotnet/` | `LigariaIA` | `LIGARIA_IA_CONNECTION` |
| Ligaria Friends | `friends/dotnet/` | `Ligaria_Friends` | `LIGARIA_FRIENDS_CONNECTION` |

## Configuración (nada de esto va en el repositorio)

| Clave | Desarrollo | Producción |
|---|---|---|
| `ConnectionStrings__LigariaIA` / `__LigariaFriends` | user-secrets o variable | variable de entorno |
| `Jwt__Key` (≥ 32 caracteres) | opcional: se genera una clave efímera al arrancar | **obligatoria**; sin ella la API no arranca |
| `Reset__UrlBase`, `Reset__From`, `Reset__SmtpHost/Port/User/Password/Ssl` | `Reset:LogLinks=true` escribe el enlace en el log | obligatorias para enviar el correo de recuperación |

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
