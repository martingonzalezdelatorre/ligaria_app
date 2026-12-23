import 'package:flutter/material.dart';
import '../data/mock_comunidad_repositorio.dart';
import '../domain/modelos.dart';
import '../domain/repositorio.dart';

enum Orden { cercanos, nivelSimilar, activos, nuevos }

enum Fecha { cualquiera, hoy, manana, finDeSemana, semana }

enum NivelBanda { cualquiera, iniciacion, intermedio, avanzado }

/// Filtros de «Descubrir jugadores».
class FiltrosJugadores {
  const FiltrosJugadores({
    this.deporte,
    this.nivel = const RangeValues(1, 7),
    this.genero,
    this.edad = const RangeValues(16, 80),
    this.distanciaMaxKm = 50,
    this.franjas = const {},
    this.mano,
  });

  final Disciplina? deporte;
  final RangeValues nivel, edad;
  final Genero? genero;
  final double distanciaMaxKm;
  final Set<Franja> franjas;
  final Mano? mano;

  static const ninguno = FiltrosJugadores();

  bool get nivelActivo => nivel.start > 1 || nivel.end < 7;
  bool get edadActiva => edad.start > 16 || edad.end < 80;
  bool get distanciaActiva => distanciaMaxKm < 50;

  /// Número de filtros activos (el deporte cuenta).
  int get activos => [
    deporte != null,
    nivelActivo,
    genero != null,
    edadActiva,
    distanciaActiva,
    franjas.isNotEmpty,
    mano != null,
  ].where((b) => b).length;

  FiltrosJugadores copyWith({
    Object? deporte = _nada,
    RangeValues? nivel,
    Object? genero = _nada,
    RangeValues? edad,
    double? distanciaMaxKm,
    Set<Franja>? franjas,
    Object? mano = _nada,
  }) => FiltrosJugadores(
    deporte: identical(deporte, _nada) ? this.deporte : deporte as Disciplina?,
    nivel: nivel ?? this.nivel,
    genero: identical(genero, _nada) ? this.genero : genero as Genero?,
    edad: edad ?? this.edad,
    distanciaMaxKm: distanciaMaxKm ?? this.distanciaMaxKm,
    franjas: franjas ?? this.franjas,
    mano: identical(mano, _nada) ? this.mano : mano as Mano?,
  );
}

const _nada = Object();

/// Filtros de «Hay partido».
class FiltrosPartidos {
  const FiltrosPartidos({
    this.deporte,
    this.fecha = Fecha.cualquiera,
    this.localidad,
    this.nivel = NivelBanda.cualquiera,
    this.soloConPlazas = false,
  });
  final Disciplina? deporte;
  final Fecha fecha;
  final String? localidad;
  final NivelBanda nivel;
  final bool soloConPlazas;

  int get activos => [
    deporte != null,
    fecha != Fecha.cualquiera,
    localidad != null,
    nivel != NivelBanda.cualquiera,
    soloConPlazas,
  ].where((b) => b).length;

  FiltrosPartidos copyWith({
    Object? deporte = _nada,
    Fecha? fecha,
    Object? localidad = _nada,
    NivelBanda? nivel,
    bool? soloConPlazas,
  }) => FiltrosPartidos(
    deporte: identical(deporte, _nada) ? this.deporte : deporte as Disciplina?,
    fecha: fecha ?? this.fecha,
    localidad: identical(localidad, _nada) ? this.localidad : localidad as String?,
    nivel: nivel ?? this.nivel,
    soloConPlazas: soloConPlazas ?? this.soloConPlazas,
  );
}

enum Carga { cargando, listo, error }

/// Borrador del asistente «Crear partido».
class BorradorPartido {
  Disciplina? deporte;
  DateTime? dia;
  TimeOfDay? hora;
  Club? club;
  String? pista;
  RangeValues nivel = const RangeValues(2, 4.5);
  int plazas = 4;
  ModoPartido modo = ModoPartido.amistoso;
  ReglasPickleball reglas = const ReglasPickleball();
  String titulo = '';
  String descripcion = '';
}

/// Estado centralizado de la capa social. Sin lógica de presentación: los widgets solo escuchan
/// y llaman a sus acciones.
class ComunidadStore extends ChangeNotifier {
  ComunidadStore({ComunidadRepositorio? repo}) : _repo = repo ?? MockComunidadRepositorio();

  final ComunidadRepositorio _repo;

  Carga carga = Carga.cargando;
  late Jugador yo;
  List<Jugador> _jugadores = const [];
  List<Partido> _partidos = const [];
  List<Actividad> actividad = const [];
  List<Club> clubes = const [];
  List<Aviso> _avisos = const [];
  final Map<String, EstadoAmistad> _amistades = {};
  final Set<String> _avisarme = {};

  // Estado de las pantallas.
  FiltrosJugadores filtros = FiltrosJugadores.ninguno;
  FiltrosPartidos filtrosPartidos = const FiltrosPartidos();
  Orden orden = Orden.cercanos;
  String consulta = '';
  int _seq = 0;

  Future<void> cargar() async {
    carga = Carga.cargando;
    notifyListeners();
    try {
      final d = await _repo.cargar();
      yo = d.yo;
      _jugadores = d.jugadores;
      _partidos = d.partidos;
      actividad = d.actividad;
      clubes = d.clubes;
      _avisos = d.avisos;
      _amistades
        ..clear()
        ..addAll(d.amistades);
      carga = Carga.listo;
    } catch (_) {
      carga = Carga.error;
    }
    notifyListeners();
  }

  // ---- Jugadores -----------------------------------------------------------------------------

  List<Jugador> get jugadores => _jugadores;

  Jugador? jugador(String id) {
    if (id == yo.id) return yo;
    for (final j in _jugadores) {
      if (j.id == id) return j;
    }
    return null;
  }

  EstadoAmistad estado(String id) => _amistades[id] ?? EstadoAmistad.ninguna;

  List<Jugador> _con(EstadoAmistad e) => [
    for (final j in _jugadores)
      if (estado(j.id) == e) j,
  ];

  List<Jugador> get amigos => _con(EstadoAmistad.amigo);
  List<Jugador> get recibidas => _con(EstadoAmistad.recibida);
  List<Jugador> get enviadas => _con(EstadoAmistad.enviada);

  /// Sugerencias: gente sin relación, la más cercana y con nivel parecido primero.
  List<Jugador> get sugerencias {
    final l = _con(EstadoAmistad.ninguna)
      ..sort((a, b) => _afinidad(a).compareTo(_afinidad(b)));
    return l;
  }

  double _afinidad(Jugador j) => j.distanciaKm / 10 + (j.nivel - yo.nivel).abs();

  /// Destacados: los jugadores más activos.
  List<Jugador> get destacados =>
      ([..._jugadores]..sort((a, b) => b.actividad.compareTo(a.actividad))).take(8).toList();

  List<Jugador> get cercanos =>
      ([..._jugadores.where((j) => estado(j.id) != EstadoAmistad.amigo)]
            ..sort((a, b) => a.distanciaKm.compareTo(b.distanciaKm)))
          .toList();

  /// Resultado de «Descubrir» con consulta, filtros y orden aplicados.
  List<Jugador> get resultados {
    final r = _filtrar(usarConsulta: true);
    switch (orden) {
      case Orden.cercanos:
        r.sort((a, b) => a.distanciaKm.compareTo(b.distanciaKm));
      case Orden.nivelSimilar:
        r.sort((a, b) => (a.nivel - yo.nivel).abs().compareTo((b.nivel - yo.nivel).abs()));
      case Orden.activos:
        r.sort((a, b) => b.actividad.compareTo(a.actividad));
      case Orden.nuevos:
        r.sort((a, b) => b.desde.compareTo(a.desde));
    }
    return r;
  }

  /// Jugadores de Inicio: filtros activos, sin los que ya son amigos, del más cercano al más lejano.
  List<Jugador> get cercanosFiltrados =>
      _filtrar(usarConsulta: false).where((j) => estado(j.id) != EstadoAmistad.amigo).toList()
        ..sort((a, b) => a.distanciaKm.compareTo(b.distanciaKm));

  List<Jugador> _filtrar({required bool usarConsulta}) {
    final q = usarConsulta ? _norm(consulta) : '';
    final f = filtros;
    return _jugadores.where((j) {
      if (q.isNotEmpty && !_norm('${j.nombre} ${j.localidad}').contains(q)) return false;
      if (f.deporte != null && !j.niveles.containsKey(f.deporte)) return false;
      final nivel = f.deporte == null ? j.nivel : (j.niveles[f.deporte] ?? 0);
      if (nivel < f.nivel.start || nivel > f.nivel.end) return false;
      if (f.genero != null && j.genero != f.genero) return false;
      if (j.edad < f.edad.start || j.edad > f.edad.end) return false;
      if (j.distanciaKm > f.distanciaMaxKm) return false;
      if (f.franjas.isNotEmpty && !j.franjas.containsAll(f.franjas)) return false;
      if (f.mano != null && j.mano != f.mano) return false;
      return true;
    }).toList();
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .trim();

  void buscar(String q) {
    consulta = q;
    notifyListeners();
  }

  void filtrar(FiltrosJugadores f) {
    filtros = f;
    notifyListeners();
  }

  void ordenar(Orden o) {
    orden = o;
    notifyListeners();
  }

  /// Alterna el deporte del filtro (chips de Inicio).
  void alternarDeporte(Disciplina d) =>
      filtrar(filtros.copyWith(deporte: filtros.deporte == d ? null : d));

  // ---- Amistad -------------------------------------------------------------------------------

  void enviarSolicitud(String id) => _poner(id, EstadoAmistad.enviada);
  void cancelarSolicitud(String id) => _poner(id, EstadoAmistad.ninguna);
  void rechazarSolicitud(String id) => _poner(id, EstadoAmistad.ninguna);
  void aceptarSolicitud(String id) => _poner(id, EstadoAmistad.amigo);
  void eliminarAmigo(String id) => _poner(id, EstadoAmistad.ninguna);

  void _poner(String id, EstadoAmistad e) {
    _amistades[id] = e;
    notifyListeners();
  }

  // ---- Partidos ------------------------------------------------------------------------------

  List<Partido> get partidos => ([..._partidos]..sort((a, b) => a.inicio.compareTo(b.inicio)));

  Partido? partido(String id) {
    for (final p in _partidos) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Inscritos de [p], en orden de llegada.
  List<Jugador> jugadoresDe(Partido p) => [for (final id in p.inscritos) ?jugador(id)];

  bool inscrito(Partido p) => p.inscritos.contains(yo.id);
  bool avisarme(String id) => _avisarme.contains(id);

  List<Partido> get misPartidos => [
    for (final p in partidos)
      if (inscrito(p)) p,
  ];

  /// Próximos partidos abiertos (sin cancelar) para Inicio.
  List<Partido> get proximos => [
    for (final p in partidos)
      if (!p.cancelado && p.libres > 0 && !inscrito(p)) p,
  ];

  List<Partido> get partidosFiltrados {
    final f = filtrosPartidos;
    final hoy = DateTime.now();
    final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day);
    bool fechaOk(Partido p) {
      final dias = DateTime(p.inicio.year, p.inicio.month, p.inicio.day).difference(inicioHoy).inDays;
      return switch (f.fecha) {
        Fecha.cualquiera => true,
        Fecha.hoy => dias == 0,
        Fecha.manana => dias == 1,
        Fecha.semana => dias >= 0 && dias < 7,
        Fecha.finDeSemana => p.inicio.weekday >= DateTime.saturday && dias < 8,
      };
    }

    bool nivelOk(Partido p) => switch (f.nivel) {
      NivelBanda.cualquiera => true,
      NivelBanda.iniciacion => p.nivelMin < 3,
      NivelBanda.intermedio => p.nivelMax >= 3 && p.nivelMin <= 5,
      NivelBanda.avanzado => p.nivelMax > 5,
    };

    return [
      for (final p in partidos)
        if ((f.deporte == null || p.deporte == f.deporte) &&
            fechaOk(p) &&
            (f.localidad == null || p.localidad == f.localidad) &&
            nivelOk(p) &&
            (!f.soloConPlazas || (p.libres > 0 && !p.cancelado)))
          p,
    ];
  }

  List<String> get localidadesPartidos => ({for (final p in _partidos) p.localidad}.toList()..sort());

  void filtrarPartidos(FiltrosPartidos f) {
    filtrosPartidos = f;
    notifyListeners();
  }

  /// Simula la latencia de red de las acciones sobre partidos.
  Future<void> _espera() => Future<void>.delayed(const Duration(milliseconds: 350));

  /// Mixto: cada equipo lleva un hombre y una mujer (Art. 12.1.b), así que quien participa
  /// debe indicar género. Devuelve el motivo si el jugador no puede, o null.
  String? motivoGeneroMixto() => yo.genero == Genero.otro
      ? 'El mixto exige indicar tu género (hombre o mujer) en el perfil.'
      : null;

  /// Motivo por el que el jugador no puede apuntarse a [p], o null si puede. En mixto no caben
  /// más de plazas/2 jugadores de cada género.
  String? motivoNoPuedeUnirse(Partido p) {
    if (p.reglas?.modalidad != ModalidadPickleball.mixto) return null;
    final sinGenero = motivoGeneroMixto();
    if (sinGenero != null) return sinGenero;
    final mismos = p.inscritos
        .where((id) => jugador(id)?.genero == yo.genero)
        .length;
    if (mismos >= p.plazas ~/ 2) {
      return 'En este mixto ya están cubiertas las plazas de ${yo.genero == Genero.mujer ? 'mujer' : 'hombre'}.';
    }
    return null;
  }

  Future<void> unirse(String id) async {
    await _espera();
    final p = partido(id);
    if (p == null ||
        p.cancelado ||
        p.libres <= 0 ||
        inscrito(p) ||
        motivoNoPuedeUnirse(p) != null)
      return;
    _reemplazar(p.copyWith(inscritos: [...p.inscritos, yo.id]));
  }

  Future<void> salir(String id) async {
    await _espera();
    final p = partido(id);
    if (p == null || !inscrito(p)) return;
    _reemplazar(p.copyWith(inscritos: [...p.inscritos]..remove(yo.id)));
  }

  void alternarAvisarme(String id) {
    if (!_avisarme.add(id)) _avisarme.remove(id);
    notifyListeners();
  }

  void _reemplazar(Partido nuevo) {
    _partidos = [for (final p in _partidos) p.id == nuevo.id ? nuevo : p];
    notifyListeners();
  }

  /// Publica el borrador y devuelve el partido creado.
  Future<Partido> crear(BorradorPartido b) async {
    await _espera();
    final h = b.hora!;
    final dia = b.dia!;
    final club = b.club!;
    final deporte = b.deporte!;
    final p = Partido(
      id: 'm${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      titulo: b.titulo.trim().isEmpty
          ? '${switch (deporte) {
              Disciplina.padel => 'Pádel',
              Disciplina.tenis => 'Tenis',
              Disciplina.pickleball => 'Pickleball',
            }} en ${club.localidad}'
          : b.titulo.trim(),
      deporte: deporte,
      inicio: DateTime(dia.year, dia.month, dia.day, h.hour, h.minute),
      club: club.nombre,
      localidad: club.localidad,
      pista: b.pista ?? '',
      nivelMin: b.nivel.start,
      nivelMax: b.nivel.end,
      plazas: deporte == Disciplina.pickleball
          ? b.reglas.modalidad.plazas
          : b.plazas,
      inscritos: [yo.id],
      organizadorId: yo.id,
      precio: club.precio,
      descripcion: b.descripcion.trim(),
      modalidad: b.modo,
      reglas: deporte == Disciplina.pickleball ? b.reglas : null,
    );
    _partidos = [..._partidos, p];
    notifyListeners();
    return p;
  }

  // ---- Avisos --------------------------------------------------------------------------------

  List<Aviso> get avisos => _avisos;
  int get avisosSinLeer => _avisos.where((a) => !a.leido).length;

  void marcarAvisosLeidos() {
    _avisos = [
      for (final a in _avisos)
        Aviso(id: a.id, titulo: a.titulo, detalle: a.detalle, hace: a.hace, jugadorId: a.jugadorId, leido: true),
    ];
    notifyListeners();
  }

  // ---- Perfil --------------------------------------------------------------------------------

  void editarPerfil({String? nombre, String? bio, String? localidad, Set<Disciplina>? deportes}) {
    yo = yo.copyWith(nombre: nombre, bio: bio, localidad: localidad, deportes: deportes);
    notifyListeners();
  }
}
