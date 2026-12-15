# Instala y ejecuta Ligaria Friends en el Android conectado por USB,
# con la configuración por defecto de la app (API local, ver lib/core/config.dart; otra API: --dart-define=API_URL=...).
# Uso: .\run_android.ps1            (modo release, como producción)
#      .\run_android.ps1 -Debug     (modo debug con hot reload)
param([switch]$Debug)

Set-Location $PSScriptRoot

$modo = if ($Debug) { '--debug' } else { '--release' }
flutter run $modo
