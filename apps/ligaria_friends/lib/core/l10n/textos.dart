/// Textos de la interfaz editorial, centralizados para poder migrarlos a los `.arb` (gen-l10n)
/// sin tocar los widgets. Cada clave es un getter o método: la migración consiste en
/// sustituir su cuerpo por `context.l10n.<clave>`.
abstract final class T {
  static const marca = 'Ligaria';
  static const marcaSub = 'Friends';
  static const lema = 'Discover players. Find your people. Play together.';

  // Navegación
  static const navInicio = 'Inicio';
  static const navDescubrir = 'Descubrir';
  static const navPartidos = 'Partidos';
  static const navAmigos = 'Amigos';
  static const navPerfil = 'Perfil';

  // Inicio
  static const inicioTitulo = 'Encuentra tu comunidad.';
  static const inicioTituloEnfasis = 'comunidad.';
  static const inicioSub = 'Conoce jugadores, comparte tu pasión y encuentra compañeros de juego.';
  static const inicioBuscar = 'Buscar jugadores, clubes o zonas...';
  static const secCerca = 'Jugadores cerca de ti';
  static const secDestacados = 'Jugadores destacados';
  static const secActividad = 'Actividad de tu comunidad';
  static const secProximoPartido = 'Encuentra tu próximo partido';

  // Filtros
  static const tenis = 'Tenis';
  static const padel = 'Pádel';
  static const pickleball = 'Pickleball';
  static const ubicacion = 'Ubicación';
  static const nivel = 'Nivel';
  static const verTodos = 'Ver todos';

  // Descubrir
  static const descubrirTitulo = 'Descubre jugadores.';
  static const descubrirBuscar = 'Nombre, club o localidad...';
  static const ordCercanos = 'Más cercanos';
  static const ordNivel = 'Nivel similar';
  static const ordActivos = 'Más activos';
  static const ordNuevos = 'Nuevos jugadores';
  static const filtros = 'Filtros';
  static const aplicar = 'Aplicar filtros';
  static const limpiar = 'Limpiar';
  static const sinResultadosTitulo = 'Nadie con esos criterios.';
  static const sinResultadosTexto = 'Prueba a ampliar la distancia o a quitar algún filtro.';

  // Amistad
  static const anadirAmigo = 'Añadir';
  static const solicitudEnviada = 'Enviada';
  static const amigos = 'Amigos';
  static const aceptar = 'Aceptar';
  static const rechazar = 'Rechazar';
  static const cancelar = 'Cancelar';
  static const verPerfil = 'Ver perfil';

  // Amigos
  static const amigosTitulo = 'Tu comunidad.';
  static const tabMisAmigos = 'Mis amigos';
  static const tabRecibidas = 'Solicitudes recibidas';
  static const tabEnviadas = 'Solicitudes enviadas';
  static const tabSugerencias = 'Sugerencias';
  static const amigosBuscar = 'Buscar en tu comunidad...';
  static const vacioAmigosTitulo = 'Todavía no has creado tu comunidad.';
  static const vacioAmigosTexto = 'Descubre jugadores cerca de ti y empieza a conectar.';
  static const descubrirJugadores = 'Descubrir jugadores';

  // Partidos
  static const partidosTitulo = 'Hay partido.';
  static const crearPartido = 'Crear partido';
  static const fecha = 'Fecha';
  static const plazasDisponibles = 'Plazas disponibles';
  static const unirmePartido = 'Unirme al partido';
  static const verPartido = 'Ver partido';

  // Perfil
  static const editarPerfil = 'Editar perfil';
  static const enviarMensaje = 'Enviar mensaje';
  static const invitarPartido = 'Invitar a partido';

  // Estados
  static const errorTitulo = 'No hemos podido cargar los datos.';
  static const errorTexto = 'Comprueba tu conexión e inténtalo de nuevo.';
  static const reintentar = 'Reintentar';
  static const cargando = 'Cargando';
}
