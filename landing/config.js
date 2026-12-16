// Configuración pública de la web (no pongas aquí ningún secreto).
window.LIGARIA = {
  // URL base de la API .NET de Ligaria IA, sin barra final (p. ej. https://api.tu-dominio.es).
  // Vacía = los formularios muestran «no configurado todavía». La API debe tener esta web en Cors:Origins.
  // En local (localhost) apunta a la API arrancada en el equipo; en producción hay que poner aquí su URL pública.
  apiUrl: ['localhost', '127.0.0.1'].includes(location.hostname) ? 'http://localhost:5152' : '',
  appUrl: 'https://app-escuelas.ligaria.es/',  // URL de la app Flutter
};
