import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/auth.dart';
import 'api_liga_repository.dart';
import 'models.dart';

/// Acceso a datos de competiciones. Las pantallas dependen solo de esta interfaz;
/// en los tests se sustituye con un mock (mocktail).
///
/// Contrato de acceso a datos; la implementación real habla con la API .NET (`ApiLigaRepository`).
abstract class LigaRepository {
  // ── Común / jugador / familia ──
  Future<List<Liga>> misLigas();
  Future<List<MiEquipo>> misEquipos();
  Future<List<EncuentroVista>> encuentros(String ligaId);
  Future<List<Descanso>> descansos(String ligaId);
  Future<List<FilaClasificacion>> clasificacion(String ligaId);
  Future<List<Ficha>> misFichas();

  /// En qué equipos juegan mis hijos (y yo).
  Future<List<JugadorMio>> misJugadoresPorEquipo();

  /// Convocatorias de un partido pendiente o, sin [encuentroId], aquellas a las que puedo responder.
  Future<List<Convocatoria>> convocatorias({String? encuentroId});

  /// Apunta (o excusa) a un jugador en un partido.
  Future<void> responderConvocatoria(
    String encuentroId,
    String jugadorId,
    bool asiste,
  );

  /// Fija la lista de convocados de un equipo.
  Future<void> convocar(
    String encuentroId,
    String equipoId,
    List<String> jugadorIds,
  );

  /// Entrenos de mis equipos (como jugador, familia o entrenador), por fecha.
  Future<List<Entreno>> misEntrenos();

  // ── Entrenador ──
  /// Asigna un entreno a un equipo que entreno (o de mi escuela si la administro).
  Future<void> crearEntreno(
    String equipoId,
    DateTime fecha, {
    int? duracionMin,
    String? lugar,
    String? notas,
  });
  Future<void> actualizarEntreno(
    String entrenoId,
    String equipoId,
    DateTime fecha, {
    int? duracionMin,
    String? lugar,
    String? notas,
  });
  Future<void> eliminarEntreno(String entrenoId);
  Future<List<Jugador>> jugadores(String equipoId);
  Future<DetalleEncuentro> detalleEncuentro(String encuentroId);

  /// resultado: {"incomparecencia": null|"local"|"visitante",
  ///   "partidos":[{"orden":1,"local":[jugadorId],"visitante":[jugadorId],"sets":[[6,4],[3,6]]}]}
  /// El entrenador de uno de los equipos lo registra una vez; la organización puede corregirlo.
  Future<void> registrarResultado(
    String encuentroId,
    Map<String, dynamic> resultado,
  );

  // ── Administrador de escuela ──
  Future<List<JugadorLite>> jugadoresOrg(String orgId);
  Future<void> crearJugador(
    String orgId,
    String nombre,
    String apellidos,
    DateTime fechaNacimiento,
  );
  Future<List<EquipoLite>> equipos(String orgId);

  /// ¿Tiene algún equipo de la organización inscrito (o con la inscripción pendiente) en una liga?
  Future<bool> tieneInscripciones(String orgId);

  /// Inscripciones (en cualquier estado) de los equipos de [orgId] en ligas de cualquier organizador.
  Future<List<InscripcionVista>> inscripcionesEscuela(String orgId);

  /// ¿Se ha invitado ya a algún entrenador a la organización (aunque aún no se haya registrado)?
  Future<bool> tieneInvitacionEntrenador(String orgId);

  /// Pone la categoría de edad a un equipo que todavía no la tiene.
  Future<void> asignarCategoriaEquipo(
    String equipoId,
    CategoriaEquipo categoria,
  );

  Future<void> crearEquipo(
    String orgId,
    String nombre,
    String deporteId, {
    CategoriaEquipo? categoria,
  });
  Future<void> anadirJugador(String equipoId, String jugadorId);
  Future<void> asignarEntrenador(String equipoId, String usuarioId);

  /// Cambia el nombre del equipo y, si se indica, su categoría (años de nacimiento admitidos).
  /// El servidor no deja cambiar la categoría de un equipo inscrito en una liga.
  Future<void> actualizarEquipo(
    String equipoId,
    String nombre, {
    CategoriaEquipo? categoria,
  });

  /// Elimina un equipo que no esté inscrito en ninguna liga (con su plantilla, entrenadores y entrenos).
  Future<void> eliminarEquipo(String equipoId);
  Future<void> quitarJugador(String equipoId, String jugadorId);

  /// Entrenadores asignados al equipo.
  Future<List<UsuarioEscuela>> entrenadoresEquipo(String equipoId);
  Future<void> quitarEntrenador(String equipoId, String usuarioId);
  Future<List<UsuarioEscuela>> usuarios(String orgId);
  Future<void> invitar(
    String orgId,
    String email,
    Rol rol, {
    String? jugadorId,
  });
  Future<List<LigaAbierta>> ligasAbiertas();

  /// Devuelve el estado resultante: 'aceptada' (organiza la propia escuela) o 'pendiente'
  /// (el organizador de la liga debe aprobarla).
  /// [categoriaId] solo hace falta si la liga tiene varias categorías.
  Future<String> inscribirEquipo(
    String ligaId,
    String equipoId, {
    String? categoriaId,
  });

  /// Categorías de una liga (las de mis ligas y las de las ligas abiertas a mi escuela).
  Future<List<CategoriaLiga>> categorias(String ligaId);
  Future<List<Deporte>> deportes();

  /// Invitaciones de otras organizaciones pendientes de responder.
  Future<List<MiInvitacion>> misInvitaciones();

  /// Acepta o rechaza la invitación de [ligaId] en nombre de la escuela [escuelaId].
  Future<void> responderInvitacion(
    String ligaId,
    String escuelaId, {
    required bool aceptar,
  });

  // ── Organizador ──
  Future<List<Liga>> ligasOrganizadas(String orgId);

  /// [tipo]: código de competicion_tipo (MUNICIPAL | ENTRE_ESCUELAS | ESCUELA | AMIGOS).
  /// [visibilidad]: PUBLICA (se ofrece a todas las escuelas) | PRIVADA (solo escuelas invitadas).
  Future<void> crearLiga({
    required String orgId,
    required String deporteId,
    required String nombre,
    required String tipo,
    DateTime? fechaInicio,
    DateTime? fechaFin,
    String visibilidad = 'PUBLICA',
    Puntuacion puntuacion = puntuacionPorDefecto,

    /// competicion_formato: LIGA | ELIMINATORIA | MIXTO (grupos y playoff).
    String formato = 'LIGA',
    Marcador marcador = marcadorPorDefecto,
    CategoriaEquipo? categoria,
  });

  /// Fija juegos por set y sets por partido (solo mientras no haya resultados).
  Future<void> configurarMarcador(String ligaId, Marcador marcador);

  /// Cambia los puntos por victoria, empate y derrota (solo mientras la liga está en borrador).
  Future<void> configurarPuntuacion(String ligaId, Puntuacion puntuacion);
  Future<void> crearCategoria(
    String ligaId,
    String nombre, {
    String? genero,
    int? edadMin,
    int? edadMax,
    String? nivel,
  });

  /// Solo se elimina una categoría sin equipos y nunca la última de la liga.
  Future<void> eliminarCategoria(String categoriaId);

  /// Organizadores de ligas de la organización (su equipo). Se invitan con [invitar] y el rol organizadorLiga.
  Future<List<UsuarioEscuela>> organizadoresOrg(String orgId);

  /// Co-organizadores de la liga.
  Future<List<OrganizadorLiga>> organizadores(String ligaId);

  /// Da a una persona la gestión de esta liga. Devuelve 'asignado' si ya tenía cuenta o 'invitado' si se
  /// activará cuando se registre con ese correo.
  Future<String> asignarOrganizador(String ligaId, String email);

  /// Retira una invitación de co-organizador que aún no se ha activado.
  Future<void> retirarInvitacionOrganizador(String ligaId, String email);
  Future<void> quitarOrganizador(String ligaId, String usuarioId);

  /// Escuelas invitadas a una liga y su respuesta.
  Future<List<InvitacionLiga>> invitacionesLiga(String ligaId);

  /// Escuelas a las que se puede invitar.
  Future<List<EscuelaInvitable>> escuelasInvitables();
  Future<void> invitarEscuela(String ligaId, String escuelaId);

  /// Retira una invitación mientras la escuela no tenga equipos inscritos.
  Future<void> retirarInvitacion(String ligaId, String escuelaId);

  /// Categoría de edad de una liga en borrador.
  Future<void> configurarCategoria(String ligaId, CategoriaEquipo categoria);

  Future<void> editarLiga(
    String ligaId, {
    required String nombre,
    DateTime? fechaInicio,
    DateTime? fechaFin,
  });

  /// Fecha y hora, sede y pista de un partido (null borra el dato) y, si se indica, su estado
  /// ('PROGRAMADO', 'APLAZADO' o 'SUSPENDIDO'). Avisa a los equipos y a sus participantes.
  Future<void> programarEncuentro(
    String encuentroId, {
    DateTime? fechaHora,
    String? sede,
    String? pista,
    String? estado,
  });

  /// Marca un partido pendiente como 'PROGRAMADO', 'APLAZADO' o 'SUSPENDIDO'.
  Future<void> cambiarEstadoEncuentro(String encuentroId, String estado);

  /// Orden de los criterios de desempate (valores de [criteriosDesempate]).
  Future<void> fijarDesempate(String ligaId, List<String> criterios);

  /// Cierra la liga (debe estar en curso) o la reabre.
  Future<void> finalizarLiga(String ligaId);
  Future<void> reabrirLiga(String ligaId);

  /// Abre la liga a la inscripción de equipos.
  Future<void> publicarLiga(String ligaId);

  /// En una liga de formato MIXTO, [grupos] es el número de grupos (2 por defecto).
  Future<int> generarCalendario(
    String ligaId, {
    DateTime? inicio,
    int diasEntreJornadas = 7,
    int vueltas = 1,
    int? grupos,
    int individuales = 2,
    int dobles = 1,
  });

  /// Genera el cuadro de una eliminatoria (la primera ronda; las siguientes se crean solas).
  Future<int> generarEliminatoria(
    String ligaId, {
    DateTime? inicio,
    int individuales = 2,
    int dobles = 1,
  });

  /// Con la fase de grupos terminada, crea el playoff con los [clasifican] primeros de cada grupo.
  Future<int> generarPlayoff(
    String ligaId, {
    int clasifican = 2,
    DateTime? inicio,
    int individuales = 2,
    int dobles = 1,
  });

  /// Equipos que pasan directamente de ronda en una eliminatoria.
  Future<List<Descanso>> pasanDirecto(String ligaId);

  /// Solicitudes de inscripción de una liga (pendientes y resueltas).
  Future<List<InscripcionVista>> inscripciones(String ligaId);

  /// Acepta o rechaza una inscripción pendiente.
  Future<void> resolverInscripcion(
    String inscripcionId, {
    required bool aceptar,
  });

  // ── Administrador de la plataforma ──
  Future<List<OrganizacionAdmin>> organizaciones();
  Future<void> crearOrganizacion(String nombre, String tipo, {String? ciudad});
}

final ligaRepositoryProvider = Provider<LigaRepository>(
  (ref) => ApiLigaRepository(ref.watch(apiProvider)),
);

