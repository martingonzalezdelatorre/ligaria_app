/// Configuración de la app. Por defecto apunta a la API local de desarrollo; para otro entorno:
/// flutter run --dart-define=API_URL=https://api.ligaria.es
class AppConfig {
  /// URL base de la API .NET de Ligaria IA (sin barra final).
  static const apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:5152',
  );

  /// Página de registro de madres, padres y tutores (landing); es el enlace que la escuela les envía.
  static const familiasUrl = String.fromEnvironment(
    'FAMILIAS_URL',
    defaultValue: 'https://escuelas.ligaria.es/familias.html',
  );

  /// Formulario de alta de escuelas, ayuntamientos y organizadores (landing).
  static const registroUrl = String.fromEnvironment(
    'REGISTRO_URL',
    defaultValue: 'https://escuelas.ligaria.es/#registro',
  );

  /// Correo al que escribir para pedir el desbloqueo de una cuenta bloqueada por intentos fallidos.
  static const correoSoporte = 'info@ligaria.es';
  static bool get configurada => apiUrl.isNotEmpty;
}
