// Configuración pública de la web de Ligaria Friends (no pongas aquí ningún secreto).
window.FRIENDS = {
  // URL base de la API .NET de Friends, sin barra final (p. ej. https://api-friends.tu-dominio.es).
  // Vacía = el formulario muestra «no configurado todavía». La API debe tener esta web en Cors:Origins.
  apiUrl: '',
  contactEmail: 'hola@ligaria.es',
  gtmId: 'GTM-TVMDDB6M', // Contenedor de Google Tag Manager. Solo se carga si el usuario acepta las cookies de analítica.
  gaId: '', // ID de medida de Google Analytics 4 (G-XXXXXXXXXX). Alternativa a gtmId. Si ambos están vacíos no hay analítica ni banner.
  appUrl: 'https://app-friends.ligaria.es/', // URL de la app Ligaria Friends (Flutter web)
};
