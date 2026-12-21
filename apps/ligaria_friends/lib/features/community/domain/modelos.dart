/// Modelos de dominio de la capa social (jugadores, partidos y actividad).
/// Son independientes de la UI y de cualquier backend.
library;

enum Disciplina { tenis, padel, pickleball }

enum Genero { mujer, hombre, otro }

enum Mano { derecha, izquierda, ambidiestro }

enum Franja { entreSemana, finesDeSemana, mananas, tardes }

/// Relación del usuario con otro jugador.
enum EstadoAmistad { ninguna, amigo, enviada, recibida }

enum EstadoPartido { abierto, completo, confirmado, cancelado }

enum ModoPartido { amistoso, competitivo }

/// Modalidad de pickleball: fija el número de jugadores (reglamento RFET 2026, cap. 12).
enum ModalidadPickleball {
  individual(2),
  dobles(4),
  mixto(4);

  const ModalidadPickleball(this.plazas);
  final int plazas;
}

/// Sistema de puntuación: clásico (solo puntúa quien saca) o por jugada (rally scoring).
enum SistemaPuntuacion { clasico, porJugada }

/// Reglas acordadas antes de empezar. Por defecto: dobles, clásico, un juego a 11, ganando por 2.
class ReglasPickleball {
  const ReglasPickleball({
    this.modalidad = ModalidadPickleball.dobles,
    this.sistema = SistemaPuntuacion.clasico,
    this.puntosJuego = 11,
    this.juegos = 1,
  });

  static const puntosPermitidos = [11, 15, 21];
  static const juegosPermitidos = [1, 3, 5];

  final ModalidadPickleball modalidad;
  final SistemaPuntuacion sistema;
  final int puntosJuego;

  /// Juegos del partido: 1, al mejor de 3 o al mejor de 5.
  final int juegos;

  /// Juegos que hay que ganar (1, 2 o 3).
  int get juegosParaGanar => juegos ~/ 2 + 1;

  ReglasPickleball copyWith({
    ModalidadPickleball? modalidad,
    SistemaPuntuacion? sistema,
    int? puntosJuego,
    int? juegos,
  }) => ReglasPickleball(
    modalidad: modalidad ?? this.modalidad,
    sistema: sistema ?? this.sistema,
    puntosJuego: puntosJuego ?? this.puntosJuego,
    juegos: juegos ?? this.juegos,
  );

  String get nombreModalidad => switch (modalidad) {
    ModalidadPickleball.individual => 'Individual',
    ModalidadPickleball.dobles => 'Dobles',
    ModalidadPickleball.mixto => 'Mixto',
  };

  String get nombreFormato {
    final j = juegos == 1 ? 'Un juego' : 'Al mejor de $juegos';
    return '$j a $puntosJuego, ganando por 2';
  }

  String get nombreSistema => sistema == SistemaPuntuacion.clasico
      ? 'Clásica (puntúa quien saca)'
      : 'Por jugada (rally scoring)';
}

enum TipoActividad { partidoCreado, unidoAGrupo, nuevoAmigo, partidoOrganizado }

class Jugador {
  const Jugador({
    required this.id,
    required this.nombre,
    required this.deporte,
    required this.niveles,
    required this.localidad,
    required this.distanciaKm,
    this.disponibleHoy = false,
    this.edad = 30,
    this.genero = Genero.otro,
    this.mano = Mano.derecha,
    this.bio = '',
    this.franjas = const {},
    this.partidos = 0,
    this.amigos = 0,
    this.grupos = 0,
    this.desde = 2024,
    this.actividad = 0,
    this.ultimaActividad = '',
    this.fotoUrl,
  });

  final String id, nombre, localidad, bio, ultimaActividad;
  final Disciplina deporte;

  /// Nivel (1,0–7,0) en cada deporte que practica.
  final Map<Disciplina, double> niveles;
  final double distanciaKm;
  final bool disponibleHoy;
  final int edad, partidos, amigos, grupos, desde, actividad;
  final Genero genero;
  final Mano mano;
  final Set<Franja> franjas;

  /// Foto real del jugador; sin ella se muestra el monograma.
  final String? fotoUrl;

  double get nivel => niveles[deporte] ?? niveles.values.first;
  String get nombrePila => nombre.split(' ').first;

  Jugador copyWith({String? nombre, String? bio, String? localidad, Set<Disciplina>? deportes}) {
    return Jugador(
      id: id,
      nombre: nombre ?? this.nombre,
      deporte: deporte,
      niveles: deportes == null
          ? niveles
          : {for (final d in deportes) d: niveles[d] ?? nivel},
      localidad: localidad ?? this.localidad,
      distanciaKm: distanciaKm,
      disponibleHoy: disponibleHoy,
      edad: edad,
      genero: genero,
      mano: mano,
      bio: bio ?? this.bio,
      franjas: franjas,
      partidos: partidos,
      amigos: amigos,
      grupos: grupos,
      desde: desde,
      actividad: actividad,
      ultimaActividad: ultimaActividad,
      fotoUrl: fotoUrl,
    );
  }
}

class Club {
  const Club({
    required this.id,
    required this.nombre,
    required this.localidad,
    required this.deportes,
    required this.pistas,
    required this.precio,
  });
  final String id, nombre, localidad;
  final Set<Disciplina> deportes;
  final List<String> pistas;

  /// Precio por jugador.
  final double precio;
}

class Partido {
  const Partido({
    required this.id,
    required this.titulo,
    required this.deporte,
    required this.inicio,
    required this.club,
    required this.localidad,
    required this.nivelMin,
    required this.nivelMax,
    required this.plazas,
    required this.inscritos,
    required this.organizadorId,
    this.pista = '',
    this.precio,
    this.descripcion = '',
    this.modalidad = ModoPartido.amistoso,
    this.reglas,
    this.cancelado = false,
  });

  final String id, titulo, club, localidad, pista, descripcion, organizadorId;
  final Disciplina deporte;
  final DateTime inicio;
  final double nivelMin, nivelMax;
  final int plazas;

  /// Ids de los jugadores inscritos (incluye al organizador).
  final List<String> inscritos;
  final double? precio;
  final ModoPartido modalidad;

  /// Solo pickleball.
  final ReglasPickleball? reglas;
  final bool cancelado;

  int get libres => plazas - inscritos.length;

  EstadoPartido get estado {
    if (cancelado) return EstadoPartido.cancelado;
    if (libres <= 0) return EstadoPartido.completo;
    // Confirmado: ya hay jugadores suficientes para jugar (al menos la mitad de la pista).
    if (inscritos.length >= plazas ~/ 2 + 1) return EstadoPartido.confirmado;
    return EstadoPartido.abierto;
  }

  Partido copyWith({List<String>? inscritos, bool? cancelado}) => Partido(
    id: id,
    titulo: titulo,
    deporte: deporte,
    inicio: inicio,
    club: club,
    localidad: localidad,
    nivelMin: nivelMin,
    nivelMax: nivelMax,
    plazas: plazas,
    inscritos: inscritos ?? this.inscritos,
    organizadorId: organizadorId,
    pista: pista,
    precio: precio,
    descripcion: descripcion,
    modalidad: modalidad,
    reglas: reglas,
    cancelado: cancelado ?? this.cancelado,
  );
}

class Actividad {
  const Actividad({
    required this.id,
    required this.tipo,
    required this.jugadorId,
    required this.hace,
    this.detalle = '',
    this.partidoId,
  });
  final String id, jugadorId, detalle;
  final TipoActividad tipo;
  final Duration hace;
  final String? partidoId;
}

class Aviso {
  const Aviso({
    required this.id,
    required this.titulo,
    required this.detalle,
    required this.hace,
    this.jugadorId,
    this.leido = false,
  });
  final String id, titulo, detalle;
  final Duration hace;
  final String? jugadorId;
  final bool leido;
}

/// Qué datos devuelve cada carga del repositorio.
class DatosComunidad {
  const DatosComunidad({
    required this.yo,
    required this.jugadores,
    required this.partidos,
    required this.actividad,
    required this.clubes,
    required this.avisos,
    required this.amistades,
  });
  final Jugador yo;
  final List<Jugador> jugadores;
  final List<Partido> partidos;
  final List<Actividad> actividad;
  final List<Club> clubes;
  final List<Aviso> avisos;
  final Map<String, EstadoAmistad> amistades;
}
