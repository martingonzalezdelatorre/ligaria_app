import '../domain/modelos.dart';
import '../domain/repositorio.dart';

/// DATOS DE DEMOSTRACIÓN. No hay (todavía) backend de descubrimiento de jugadores, partidos
/// abiertos ni actividad de amigos; este repositorio los simula en memoria. No sustituye a
/// ninguna integración real ni cambia los contratos de API existentes.
class MockComunidadRepositorio implements ComunidadRepositorio {
  MockComunidadRepositorio({this.latencia = const Duration(milliseconds: 450), this.fallar = false});

  final Duration latencia;

  /// Para probar el estado de error.
  bool fallar;

  static const idYo = 'yo';

  @override
  Future<DatosComunidad> cargar() async {
    if (latencia > Duration.zero) await Future<void>.delayed(latencia);
    if (fallar) throw Exception('Sin conexión (demo)');
    final ahora = DateTime.now();
    DateTime d(int dias, int h, [int m = 0]) =>
        DateTime(ahora.year, ahora.month, ahora.day + dias, h, m);

    const yo = Jugador(
      id: idYo,
      nombre: 'Álex Moreno',
      deporte: Disciplina.padel,
      niveles: {Disciplina.padel: 3.5, Disciplina.tenis: 3.0},
      localidad: 'Getafe',
      distanciaKm: 0,
      edad: 34,
      genero: Genero.otro,
      bio: 'Pádel entre semana y tenis cuando el tiempo acompaña. Me gusta jugar con gente nueva.',
      franjas: {Franja.entreSemana, Franja.tardes},
      partidos: 48,
      amigos: 12,
      grupos: 3,
      desde: 2024,
    );

    const jugadores = <Jugador>[
      Jugador(
        id: 'p1', nombre: 'Lucía Pérez', deporte: Disciplina.padel,
        niveles: {Disciplina.padel: 3.5}, localidad: 'Getafe', distanciaKm: 1.2,
        disponibleHoy: true, edad: 31, genero: Genero.mujer, mano: Mano.derecha,
        bio: 'Juego de revés y me encanta la red. Busco partidos tranquilos después del trabajo.',
        franjas: {Franja.entreSemana, Franja.tardes}, partidos: 62, amigos: 18, grupos: 4,
        desde: 2023, actividad: 9, ultimaActividad: 'Hoy, 10:20',
      ),
      Jugador(
        id: 'p2', nombre: 'Carlos Ruiz', deporte: Disciplina.tenis,
        niveles: {Disciplina.tenis: 4.0, Disciplina.padel: 3.0}, localidad: 'Leganés', distanciaKm: 3.4,
        disponibleHoy: false, edad: 38, genero: Genero.hombre, mano: Mano.izquierda,
        bio: 'Zurdo de toda la vida. Tenis los sábados por la mañana, siempre con café después.',
        franjas: {Franja.finesDeSemana, Franja.mananas}, partidos: 85, amigos: 26, grupos: 2,
        desde: 2022, actividad: 7, ultimaActividad: 'Ayer',
      ),
      Jugador(
        id: 'p3', nombre: 'Marta Gil', deporte: Disciplina.padel,
        niveles: {Disciplina.padel: 4.5}, localidad: 'Fuenlabrada', distanciaKm: 5.8,
        disponibleHoy: true, edad: 28, genero: Genero.mujer, mano: Mano.derecha,
        bio: 'Competitiva pero buena compañera. Disfruto de los partidos largos y reñidos.',
        franjas: {Franja.entreSemana, Franja.finesDeSemana, Franja.tardes}, partidos: 120, amigos: 41,
        grupos: 5, desde: 2022, actividad: 10, ultimaActividad: 'Hoy, 08:05',
      ),
      Jugador(
        id: 'p4', nombre: 'Íñigo Etxeberria', deporte: Disciplina.tenis,
        niveles: {Disciplina.tenis: 5.0}, localidad: 'Parla', distanciaKm: 8.1,
        disponibleHoy: false, edad: 42, genero: Genero.hombre, mano: Mano.derecha,
        bio: 'Antiguo jugador de club. Ahora entreno por gusto y ayudo a quien empieza.',
        franjas: {Franja.finesDeSemana, Franja.mananas}, partidos: 210, amigos: 33, grupos: 3,
        desde: 2022, actividad: 5, ultimaActividad: 'Hace 3 días',
      ),
      Jugador(
        id: 'p5', nombre: 'Sofía Navarro', deporte: Disciplina.padel,
        niveles: {Disciplina.padel: 2.5}, localidad: 'Getafe', distanciaKm: 2.0,
        disponibleHoy: true, edad: 24, genero: Genero.mujer, mano: Mano.derecha,
        bio: 'Llevo seis meses jugando y quiero mejorar. Busco gente paciente y con buen humor.',
        franjas: {Franja.entreSemana, Franja.tardes}, partidos: 14, amigos: 6, grupos: 1,
        desde: 2026, actividad: 8, ultimaActividad: 'Hoy, 12:40',
      ),
      Jugador(
        id: 'p6', nombre: 'Diego Fernández', deporte: Disciplina.padel,
        niveles: {Disciplina.padel: 3.0, Disciplina.tenis: 2.0}, localidad: 'Pinto', distanciaKm: 9.6,
        disponibleHoy: false, edad: 45, genero: Genero.hombre, mano: Mano.derecha,
        bio: 'Padre de dos, jugador de domingos. Si hay cerveza al final, mejor.',
        franjas: {Franja.finesDeSemana, Franja.mananas}, partidos: 37, amigos: 9, grupos: 2,
        desde: 2025, actividad: 3, ultimaActividad: 'Hace 5 días',
      ),
      Jugador(
        id: 'p7', nombre: 'Elena Torres', deporte: Disciplina.tenis,
        niveles: {Disciplina.tenis: 3.5}, localidad: 'Madrid', distanciaKm: 12.3,
        disponibleHoy: true, edad: 36, genero: Genero.mujer, mano: Mano.derecha,
        bio: 'Tenis en pistas de tierra siempre que puedo. Saque flojo, derecha traicionera.',
        franjas: {Franja.mananas, Franja.entreSemana}, partidos: 58, amigos: 15, grupos: 2,
        desde: 2024, actividad: 6, ultimaActividad: 'Hoy, 09:15',
      ),
      Jugador(
        id: 'p8', nombre: 'Javier Molina', deporte: Disciplina.padel,
        niveles: {Disciplina.padel: 5.5}, localidad: 'Alcorcón', distanciaKm: 14.0,
        disponibleHoy: false, edad: 33, genero: Genero.hombre, mano: Mano.izquierda,
        bio: 'Juego de drive y mucha pared. Organizo torneos amistosos cada mes.',
        franjas: {Franja.entreSemana, Franja.tardes, Franja.finesDeSemana}, partidos: 301, amigos: 57,
        grupos: 6, desde: 2022, actividad: 10, ultimaActividad: 'Hoy, 07:50',
      ),
      Jugador(
        id: 'p9', nombre: 'Paula Sanz', deporte: Disciplina.padel,
        niveles: {Disciplina.padel: 3.0}, localidad: 'Leganés', distanciaKm: 3.9,
        disponibleHoy: false, edad: 29, genero: Genero.mujer, mano: Mano.ambidiestro,
        bio: 'Ambidiestra de nacimiento, desconcertante para el rival (y para mí).',
        franjas: {Franja.finesDeSemana, Franja.tardes}, partidos: 22, amigos: 8, grupos: 1,
        desde: 2026, actividad: 4, ultimaActividad: 'Hace 2 días',
      ),
      Jugador(
        id: 'p10', nombre: 'Rubén Castillo', deporte: Disciplina.tenis,
        niveles: {Disciplina.tenis: 2.5}, localidad: 'Getafe', distanciaKm: 1.8,
        disponibleHoy: true, edad: 52, genero: Genero.hombre, mano: Mano.derecha,
        bio: 'Retomé el tenis a los 50. Cada partido es una pequeña victoria.',
        franjas: {Franja.mananas, Franja.entreSemana}, partidos: 9, amigos: 4, grupos: 1,
        desde: 2026, actividad: 6, ultimaActividad: 'Hoy, 11:00',
      ),
    ];

    const clubes = <Club>[
      Club(
        id: 'c1', nombre: 'Club Pádel Getafe Norte', localidad: 'Getafe',
        deportes: {Disciplina.padel}, pistas: ['Pista 1', 'Pista 2', 'Pista central'], precio: 5,
      ),
      Club(
        id: 'c2', nombre: 'Tenis Leganés Park', localidad: 'Leganés',
        deportes: {Disciplina.tenis, Disciplina.padel}, pistas: ['Tierra 1', 'Tierra 2', 'Rápida 1'], precio: 6,
      ),
      Club(
        id: 'c3', nombre: 'Racket Club Fuenlabrada', localidad: 'Fuenlabrada',
        deportes: {Disciplina.padel, Disciplina.tenis}, pistas: ['Pista A', 'Pista B', 'Pista C'], precio: 4.5,
      ),
    ];

    final partidos = <Partido>[
      Partido(
        id: 'm1', titulo: 'Pádel de media tarde', deporte: Disciplina.padel, inicio: d(0, 19, 30),
        club: clubes[0].nombre, localidad: 'Getafe', pista: 'Pista central', nivelMin: 3, nivelMax: 4.5,
        plazas: 4, inscritos: const ['p1', 'p5', 'p9'], organizadorId: 'p1', precio: 5,
        descripcion: 'Partido tranquilo para desconectar. Traed bolas nuevas si podéis.',
      ),
      Partido(
        id: 'm2', titulo: 'Tenis de sábado', deporte: Disciplina.tenis, inicio: d(2, 10, 0),
        club: clubes[1].nombre, localidad: 'Leganés', pista: 'Tierra 1', nivelMin: 3.5, nivelMax: 5,
        plazas: 2, inscritos: const ['p2'], organizadorId: 'p2', precio: 6,
        descripcion: 'Un set largo y, si hay ganas, otro. Café después.',
      ),
      Partido(
        id: 'm3', titulo: 'Americana de pádel', deporte: Disciplina.padel, inicio: d(1, 20, 0),
        club: clubes[2].nombre, localidad: 'Fuenlabrada', pista: 'Pista A', nivelMin: 4, nivelMax: 6,
        plazas: 4, inscritos: const ['p3', 'p8', 'p6', 'p9'], organizadorId: 'p8', precio: 4.5,
        modalidad: ModoPartido.competitivo,
        descripcion: 'Parejas rotativas. Nivel exigente, buen ambiente.',
      ),
      Partido(
        id: 'm4', titulo: 'Iniciación en pareja', deporte: Disciplina.padel, inicio: d(3, 18, 0),
        club: clubes[0].nombre, localidad: 'Getafe', pista: 'Pista 1', nivelMin: 1.5, nivelMax: 3,
        plazas: 4, inscritos: const ['p5'], organizadorId: 'p5', precio: 5,
        descripcion: 'Para quienes empiezan: sin prisa y con mucha paciencia.',
      ),
      Partido(
        id: 'm5', titulo: 'Dobles de domingo', deporte: Disciplina.tenis, inicio: d(5, 11, 30),
        club: clubes[1].nombre, localidad: 'Leganés', pista: 'Rápida 1', nivelMin: 2.5, nivelMax: 4,
        plazas: 4, inscritos: const ['p10', 'p7'], organizadorId: 'p10', precio: 6,
        modalidad: ModoPartido.amistoso,
        descripcion: 'Dobles mixtos, ritmo suave.',
      ),
      Partido(
        id: 'm6', titulo: 'Pádel anulado por lluvia', deporte: Disciplina.padel, inicio: d(1, 9, 0),
        club: clubes[2].nombre, localidad: 'Fuenlabrada', pista: 'Pista B', nivelMin: 3, nivelMax: 5,
        plazas: 4, inscritos: const ['p6', 'p9'], organizadorId: 'p6', precio: 4.5,
        cancelado: true,
        descripcion: 'Pista exterior no disponible. Lo reprogramaremos.',
      ),
    ];

    const actividad = <Actividad>[
      Actividad(id: 'a1', tipo: TipoActividad.partidoCreado, jugadorId: 'p1', hace: Duration(minutes: 35), detalle: 'Pádel de media tarde', partidoId: 'm1'),
      Actividad(id: 'a2', tipo: TipoActividad.unidoAGrupo, jugadorId: 'p3', hace: Duration(hours: 2), detalle: 'Pádel de los viernes'),
      Actividad(id: 'a3', tipo: TipoActividad.nuevoAmigo, jugadorId: 'p7', hace: Duration(hours: 5), detalle: 'Rubén Castillo'),
      Actividad(id: 'a4', tipo: TipoActividad.partidoOrganizado, jugadorId: 'p8', hace: Duration(days: 1), detalle: 'Americana de pádel', partidoId: 'm3'),
      Actividad(id: 'a5', tipo: TipoActividad.partidoCreado, jugadorId: 'p2', hace: Duration(days: 1, hours: 3), detalle: 'Tenis de sábado', partidoId: 'm2'),
    ];

    const avisos = <Aviso>[
      Aviso(id: 'n1', titulo: 'Solicitud de amistad', detalle: 'Marta Gil quiere añadirte a su comunidad.', hace: Duration(minutes: 20), jugadorId: 'p3'),
      Aviso(id: 'n2', titulo: 'Nuevo partido cerca de ti', detalle: 'Lucía Pérez ha creado «Pádel de media tarde».', hace: Duration(hours: 1), jugadorId: 'p1'),
      Aviso(id: 'n3', titulo: 'Plaza libre', detalle: 'Se ha liberado una plaza en «Americana de pádel».', hace: Duration(hours: 6), leido: true),
    ];

    const amistades = <String, EstadoAmistad>{
      'p1': EstadoAmistad.amigo,
      'p2': EstadoAmistad.amigo,
      'p7': EstadoAmistad.amigo,
      'p10': EstadoAmistad.amigo,
      'p3': EstadoAmistad.recibida,
      'p8': EstadoAmistad.recibida,
      'p4': EstadoAmistad.enviada,
    };

    return DatosComunidad(
      yo: yo,
      jugadores: jugadores,
      partidos: partidos,
      actividad: actividad,
      clubes: clubes,
      avisos: avisos,
      amistades: amistades,
    );
  }
}
