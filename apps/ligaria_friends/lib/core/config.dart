/// Configuración de la app. Por defecto apunta a la API local de desarrollo; para otro entorno:
/// `flutter run --dart-define=API_URL=https://api-friends.ligaria.es`
/// (o `--dart-define-from-file=env.json`, copiando `env.example.json`).
///
/// Dos modos:
/// * **Normal** (por defecto): habla con la API .NET de Friends, sin datos de ejemplo.
/// * **Demo** (`--dart-define=MODO=demo`): todo en memoria, con datos de ejemplo
///   (usuario `demo@ligaria.es` / `demo1234`). No usa la API.
class AppConfig {
  static const modo = String.fromEnvironment('MODO');
  static bool get demo => modo == 'demo' || !configurada;

  /// URL base de la API .NET de Ligaria Friends (sin barra final).
  static const apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:5153',
  );

  /// Páginas legales publicadas en la web de Friends.
  static const urlPrivacidad = String.fromEnvironment(
    'URL_PRIVACIDAD',
    defaultValue: 'https://friends.ligaria.es/privacidad.html',
  );
  static const urlTerminos = String.fromEnvironment(
    'URL_TERMINOS',
    defaultValue: 'https://friends.ligaria.es/terminos.html',
  );

  static bool get configurada => apiUrl.isNotEmpty;
}
