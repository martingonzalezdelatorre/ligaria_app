import '../core/api.dart';
import '../core/auth.dart';
import 'categoria_edad.dart';
import 'liga_repository.dart';
import 'models.dart';

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

/// Implementación de [LigaRepository] sobre la API .NET.
///
/// Se migra por módulos: lo que aún no tiene endpoint lanza [UnimplementedError] (ver `noSuchMethod`)
/// hasta que se mueva. Hecho: personas/equipos/usuarios, ligas (config, categorías, inscripciones, invitaciones, organizadores) calendario/encuentros/clasificación y entrenos/convocatorias.
class ApiLigaRepository implements LigaRepository {
  ApiLigaRepository(this._api);
  final ApiClient _api;

  List<Map<String, dynamic>> _lista(Object? l) =>
      (l as List).cast<Map<String, dynamic>>();

  // ───────── Personas y equipos de la organización ─────────
  @override
  Future<List<JugadorLite>> jugadoresOrg(String orgId) async =>
      _lista(await _api.get('/api/organizaciones/$orgId/jugadores'))
          .map(
            (j) => JugadorLite.fromRow({
              'id': j['id'],
              'nombre': j['nombre'],
              'apellidos': j['apellidos'],
              'fecha_nacimiento': j['fechaNacimiento'],
            }),
          )
          .toList();

  @override
  Future<void> crearJugador(
    String orgId,
    String nombre,
    String apellidos,
    DateTime fechaNacimiento,
  ) => _api.post('/api/organizaciones/$orgId/jugadores', {
    'nombre': nombre,
    'apellidos': apellidos,
    'fechaNacimiento': _iso(fechaNacimiento),
  });

  @override
  Future<List<EquipoLite>> equipos(String orgId) async =>
      _lista(await _api.get('/api/organizaciones/$orgId/equipos'))
          .map(
            (e) => EquipoLite.fromRow({
              'id': e['id'],
              'nombre': e['nombre'],
              'deporte': e['deporte'],
              'categoria': e['categoria'],
            }),
          )
          .toList();

  @override
  Future<void> crearEquipo(
    String orgId,
    String nombre,
    String deporteId, {
    CategoriaEquipo? categoria,
  }) => _api.post('/api/organizaciones/$orgId/equipos', {
    'nombre': nombre,
    'deporte': deporteId,
    'categoria': categoria?.codigo,
  });

  @override
  Future<void> asignarCategoriaEquipo(
    String equipoId,
    CategoriaEquipo categoria,
  ) => _api.put('/api/equipos/$equipoId/categoria', {
    'categoria': categoria.codigo,
  });

  @override
  Future<List<Jugador>> jugadores(String equipoId) async =>
      _lista(await _api.get('/api/equipos/$equipoId/jugadores'))
          .map(
            (j) => Jugador.fromRow({
              'jugador_id': j['jugadorId'],
              'nombre': j['nombre'],
              'apellidos': j['apellidos'],
            }),
          )
          .toList();

  @override
  Future<void> anadirJugador(String equipoId, String jugadorId) =>
      _api.post('/api/equipos/$equipoId/jugadores', {'jugadorId': jugadorId});

  @override
  Future<void> asignarEntrenador(String equipoId, String usuarioId) => _api
      .post('/api/equipos/$equipoId/entrenadores', {'usuarioId': usuarioId});

  @override
  Future<void> actualizarEquipo(
    String equipoId,
    String nombre, {
    CategoriaEquipo? categoria,
  }) => _api.put('/api/equipos/$equipoId', {
    'nombre': nombre,
    'categoria': categoria?.codigo,
  });

  @override
  Future<void> eliminarEquipo(String equipoId) =>
      _api.delete('/api/equipos/$equipoId');

  @override
  Future<void> quitarJugador(String equipoId, String jugadorId) =>
      _api.delete('/api/equipos/$equipoId/jugadores/$jugadorId');

  @override
  Future<List<UsuarioEscuela>> entrenadoresEquipo(String equipoId) async =>
      _lista(
        await _api.get('/api/equipos/$equipoId/entrenadores'),
      ).map(_usuarioEscuela).toList();

  @override
  Future<void> quitarEntrenador(String equipoId, String usuarioId) =>
      _api.delete('/api/equipos/$equipoId/entrenadores/$usuarioId');

  // ───────── Usuarios e invitaciones ─────────
  UsuarioEscuela _usuarioEscuela(Map<String, dynamic> r) => UsuarioEscuela(
    usuarioId: r['usuarioId'] as String,
    email: (r['email'] as String?) ?? '',
    nombre: r['nombre'] as String?,
    rol: r['rol'] as String,
  );

  @override
  Future<List<UsuarioEscuela>> usuarios(String orgId) async => _lista(
    await _api.get('/api/organizaciones/$orgId/usuarios'),
  ).map(_usuarioEscuela).toList();

  @override
  Future<bool> tieneInvitacionEntrenador(String orgId) async =>
      await _api.get('/api/organizaciones/$orgId/invitaciones/entrenador') ==
      true;

  @override
  Future<void> invitar(
    String orgId,
    String email,
    Rol rol, {
    String? jugadorId,
  }) => _api.post('/api/organizaciones/$orgId/invitaciones', {
    'email': email,
    'rol': rolADb(rol),
    'jugadorId': jugadorId,
  });

  @override
  Future<List<Deporte>> deportes() async => deportesDisponibles;

  // ───────── Ligas ─────────
  /// Las claves de la API están en camelCase; los `fromRow` de los modelos esperan snake_case.
  static Map<String, dynamic> _snake(Map<String, dynamic> m) => {
    for (final e in m.entries)
      e.key.replaceAllMapped(RegExp('[A-Z]'), (x) => '_${x[0]!.toLowerCase()}'):
          e.value,
  };
  Future<List<Map<String, dynamic>>> _filas(String ruta) async =>
      _lista(await _api.get(ruta)).map(_snake).toList();

  @override
  Future<List<Liga>> misLigas() async =>
      (await _filas('/api/ligas')).map(Liga.fromRow).toList();

  @override
  Future<List<Liga>> ligasOrganizadas(String orgId) async => (await _filas(
    '/api/ligas?organizacion=$orgId',
  )).map(Liga.fromRow).toList();

  @override
  Future<List<LigaAbierta>> ligasAbiertas() async =>
      (await _filas('/api/ligas/abiertas')).map(LigaAbierta.fromRow).toList();

  @override
  Future<void> crearLiga({
    required String orgId,
    required String deporteId,
    required String nombre,
    required String tipo,
    DateTime? fechaInicio,
    DateTime? fechaFin,
    String visibilidad = 'PUBLICA',
    Puntuacion puntuacion = puntuacionPorDefecto,
    String formato = 'LIGA',
    Marcador marcador = marcadorPorDefecto,
    CategoriaEquipo? categoria,
  }) => _api.post('/api/organizaciones/$orgId/ligas', {
    'nombre': nombre,
    'deporte': deporteId,
    'tipo': tipo,
    'fechaInicio': fechaInicio == null ? null : _iso(fechaInicio),
    'fechaFin': fechaFin == null ? null : _iso(fechaFin),
    'visibilidad': visibilidad,
    'puntosVictoria': puntuacion.victoria,
    'puntosEmpate': puntuacion.empate,
    'puntosDerrota': puntuacion.derrota,
    'formato': formato,
    'juegosPorSet': marcador.juegos,
    'setsPorPartido': marcador.sets,
    'superTiebreak': marcador.superTiebreak,
    'categoriaEquipo': categoria?.codigo,
  });

  @override
  Future<void> editarLiga(
    String ligaId, {
    required String nombre,
    DateTime? fechaInicio,
    DateTime? fechaFin,
  }) => _api.put('/api/ligas/$ligaId', {
    'nombre': nombre,
    'fechaInicio': fechaInicio == null ? null : _iso(fechaInicio),
    'fechaFin': fechaFin == null ? null : _iso(fechaFin),
  });

  @override
  Future<void> publicarLiga(String ligaId) =>
      _api.post('/api/ligas/$ligaId/publicar');

  @override
  Future<void> configurarCategoria(String ligaId, CategoriaEquipo categoria) =>
      _api.put('/api/ligas/$ligaId/categoria-equipo', {
        'categoria': categoria.codigo,
      });

  @override
  Future<void> configurarMarcador(String ligaId, Marcador marcador) =>
      _api.put('/api/ligas/$ligaId/marcador', {
        'juegos': marcador.juegos,
        'sets': marcador.sets,
        'superTiebreak': marcador.superTiebreak,
      });

  @override
  Future<void> configurarPuntuacion(String ligaId, Puntuacion puntuacion) =>
      _api.put('/api/ligas/$ligaId/puntuacion', {
        'victoria': puntuacion.victoria,
        'empate': puntuacion.empate,
        'derrota': puntuacion.derrota,
      });

  @override
  Future<void> fijarDesempate(String ligaId, List<String> criterios) =>
      _api.put('/api/ligas/$ligaId/desempate', {'criterios': criterios});

  // ───────── Categorías de la liga ─────────
  @override
  Future<List<CategoriaLiga>> categorias(String ligaId) async => (await _filas(
    '/api/ligas/$ligaId/categorias',
  )).map(CategoriaLiga.fromRow).toList();

  @override
  Future<void> crearCategoria(
    String ligaId,
    String nombre, {
    String? genero,
    int? edadMin,
    int? edadMax,
    String? nivel,
  }) => _api.post('/api/ligas/$ligaId/categorias', {
    'nombre': nombre,
    'genero': genero,
    'edadMin': edadMin,
    'edadMax': edadMax,
    'nivel': nivel,
  });

  @override
  Future<void> eliminarCategoria(String categoriaId) =>
      _api.delete('/api/categorias/$categoriaId');

  // ───────── Inscripciones ─────────
  @override
  Future<String> inscribirEquipo(
    String ligaId,
    String equipoId, {
    String? categoriaId,
  }) async =>
      await _api.post('/api/ligas/$ligaId/inscripciones', {
            'equipoId': equipoId,
            'categoriaId': categoriaId,
          })
          as String;

  @override
  Future<List<InscripcionVista>> inscripciones(String ligaId) async =>
      (await _filas(
        '/api/ligas/$ligaId/inscripciones',
      )).map(InscripcionVista.fromRow).toList();

  @override
  Future<List<InscripcionVista>> inscripcionesEscuela(String orgId) async =>
      (await _filas(
        '/api/organizaciones/$orgId/inscripciones',
      )).map(InscripcionVista.fromRow).toList();

  @override
  Future<bool> tieneInscripciones(String orgId) async =>
      await _api.get('/api/organizaciones/$orgId/inscripciones/existen') ==
      true;

  @override
  Future<void> resolverInscripcion(
    String inscripcionId, {
    required bool aceptar,
  }) => _api.post('/api/inscripciones/$inscripcionId/resolver', {
    'aceptar': aceptar,
  });

  // ───────── Invitaciones de escuelas ─────────
  @override
  Future<List<EscuelaInvitable>> escuelasInvitables() async => (await _filas(
    '/api/escuelas-invitables',
  )).map(EscuelaInvitable.fromRow).toList();

  @override
  Future<List<InvitacionLiga>> invitacionesLiga(String ligaId) async =>
      (await _filas(
        '/api/ligas/$ligaId/invitaciones',
      )).map(InvitacionLiga.fromRow).toList();

  @override
  Future<void> invitarEscuela(String ligaId, String escuelaId) => _api.post(
    '/api/ligas/$ligaId/invitaciones',
    {'organizacionId': escuelaId},
  );

  @override
  Future<void> retirarInvitacion(String ligaId, String escuelaId) =>
      _api.delete('/api/ligas/$ligaId/invitaciones/$escuelaId');

  @override
  Future<List<MiInvitacion>> misInvitaciones() async => (await _filas(
    '/api/invitaciones-liga',
  )).map(MiInvitacion.fromRow).toList();

  @override
  Future<void> responderInvitacion(
    String ligaId,
    String escuelaId, {
    required bool aceptar,
  }) => _api.post('/api/ligas/$ligaId/invitaciones/$escuelaId/responder', {
    'aceptar': aceptar,
  });

  // ───────── Organizadores ─────────
  @override
  Future<List<UsuarioEscuela>> organizadoresOrg(String orgId) async =>
      _lista(await _api.get('/api/organizaciones/$orgId/organizadores'))
          .map(
            (r) => UsuarioEscuela(
              usuarioId: r['usuarioId'] as String,
              email: (r['email'] as String?) ?? '',
              nombre: r['nombre'] as String?,
              rol: 'ORGANIZADOR_LIGAS',
            ),
          )
          .toList();

  @override
  Future<List<OrganizadorLiga>> organizadores(String ligaId) async =>
      (await _filas(
        '/api/ligas/$ligaId/organizadores',
      )).map(OrganizadorLiga.fromRow).toList();

  @override
  Future<String> asignarOrganizador(String ligaId, String email) async =>
      await _api.post('/api/ligas/$ligaId/organizadores', {
            'email': email.trim(),
          })
          as String;

  @override
  Future<void> retirarInvitacionOrganizador(
    String ligaId,
    String email,
  ) => _api.delete(
    '/api/ligas/$ligaId/organizadores/invitacion?email=${Uri.encodeQueryComponent(email.trim())}',
  );

  @override
  Future<void> quitarOrganizador(String ligaId, String usuarioId) =>
      _api.delete('/api/ligas/$ligaId/organizadores/$usuarioId');

  // ───────── Calendario, encuentros y clasificación ─────────
  @override
  Future<List<EncuentroVista>> encuentros(String ligaId) async => (await _filas(
    '/api/ligas/$ligaId/encuentros',
  )).map(EncuentroVista.fromRow).toList();

  @override
  Future<List<Descanso>> descansos(String ligaId) async => (await _filas(
    '/api/ligas/$ligaId/descansos',
  )).map(Descanso.fromRow).toList();

  @override
  Future<List<Descanso>> pasanDirecto(String ligaId) async => (await _filas(
    '/api/ligas/$ligaId/pasan-directo',
  )).map(Descanso.fromRow).toList();

  @override
  Future<List<FilaClasificacion>> clasificacion(String ligaId) async =>
      (await _filas(
        '/api/ligas/$ligaId/clasificacion',
      )).map(FilaClasificacion.fromRow).toList();

  @override
  Future<DetalleEncuentro> detalleEncuentro(String encuentroId) async {
    final d =
        await _api.get('/api/encuentros/$encuentroId') as Map<String, dynamic>;
    List<Map<String, dynamic>> jugadores(Map<String, dynamic> p, String lado) =>
        _lista(p['jugadores']).where((j) => j['lado'] == lado).toList();
    return DetalleEncuentro(
      incomparecencia: d['incomparecencia'] as String?,
      partidos: [
        for (final p in _lista(d['partidos']))
          PartidoDetalle(
            orden: (p['orden'] as num).toInt(),
            tipo: p['tipo'] as String,
            local: [
              for (final j in jugadores(p, 'local'))
                j['nombreMostrado'] as String,
            ],
            visitante: [
              for (final j in jugadores(p, 'visitante'))
                j['nombreMostrado'] as String,
            ],
            localIds: [
              for (final j in jugadores(p, 'local')) j['jugadorId'] as String,
            ],
            visitanteIds: [
              for (final j in jugadores(p, 'visitante'))
                j['jugadorId'] as String,
            ],
            sets: [
              for (final s in (p['sets'] as List))
                [for (final n in (s as List)) (n as num).toInt()],
            ],
          ),
      ],
    );
  }

  @override
  Future<void> registrarResultado(
    String encuentroId,
    Map<String, dynamic> resultado,
  ) => _api.put('/api/encuentros/$encuentroId/resultado', resultado);

  @override
  Future<void> programarEncuentro(
    String encuentroId, {
    DateTime? fechaHora,
    String? sede,
    String? pista,
    String? estado,
  }) => _api.put('/api/encuentros/$encuentroId/programacion', {
    'fechaHora': fechaHora?.toUtc().toIso8601String(),
    'sede': sede,
    'pista': pista,
    'estado': estado,
  });

  @override
  Future<void> cambiarEstadoEncuentro(String encuentroId, String estado) =>
      _api.put('/api/encuentros/$encuentroId/estado', {'estado': estado});

  @override
  Future<void> finalizarLiga(String ligaId) =>
      _api.post('/api/ligas/$ligaId/finalizar');

  @override
  Future<void> reabrirLiga(String ligaId) =>
      _api.post('/api/ligas/$ligaId/reabrir');

  // ── Administrador de la plataforma ──
  @override
  Future<List<OrganizacionAdmin>> organizaciones() async => (await _filas(
    '/api/admin/organizaciones',
  )).map(OrganizacionAdmin.fromRow).toList();

  @override
  Future<void> crearOrganizacion(
    String nombre,
    String tipo, {
    String? ciudad,
  }) => _api.post('/api/admin/organizaciones', {
    'nombre': nombre,
    'tipo': tipo,
    'ciudad': ciudad,
  });

  @override
  Future<int> generarCalendario(
    String ligaId, {
    DateTime? inicio,
    int diasEntreJornadas = 7,
    int vueltas = 1,
    int? grupos,
    int individuales = 2,
    int dobles = 1,
  }) async =>
      (await _api.post('/api/ligas/$ligaId/calendario', {
                'inicio': inicio == null ? null : _iso(inicio),
                'diasEntreJornadas': diasEntreJornadas,
                'vueltas': vueltas,
                'grupos': grupos,
                'individuales': individuales,
                'dobles': dobles,
              })
              as num)
          .toInt();

  @override
  Future<int> generarEliminatoria(
    String ligaId, {
    DateTime? inicio,
    int individuales = 2,
    int dobles = 1,
  }) async =>
      (await _api.post('/api/ligas/$ligaId/eliminatoria', {
                'inicio': inicio == null ? null : _iso(inicio),
                'individuales': individuales,
                'dobles': dobles,
              })
              as num)
          .toInt();

  @override
  Future<int> generarPlayoff(
    String ligaId, {
    int clasifican = 2,
    DateTime? inicio,
    int individuales = 2,
    int dobles = 1,
  }) async =>
      (await _api.post('/api/ligas/$ligaId/playoff', {
                'clasifican': clasifican,
                'inicio': inicio == null ? null : _iso(inicio),
                'individuales': individuales,
                'dobles': dobles,
              })
              as num)
          .toInt();

  // ───────── Entrenos y convocatorias ─────────
  @override
  Future<List<Entreno>> misEntrenos() async =>
      (await _filas('/api/entrenos')).map(Entreno.fromRow).toList();

  static String? _texto(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  Map<String, dynamic> _cuerpoEntreno(
    String equipoId,
    DateTime fecha,
    int? duracionMin,
    String? lugar,
    String? notas,
  ) => {
    'equipoId': equipoId,
    'fechaHora': fecha.toUtc().toIso8601String(),
    'duracionMin': duracionMin,
    'lugar': _texto(lugar),
    'notas': _texto(notas),
  };

  @override
  Future<void> crearEntreno(
    String equipoId,
    DateTime fecha, {
    int? duracionMin,
    String? lugar,
    String? notas,
  }) => _api.post(
    '/api/entrenos',
    _cuerpoEntreno(equipoId, fecha, duracionMin, lugar, notas),
  );

  @override
  Future<void> actualizarEntreno(
    String entrenoId,
    String equipoId,
    DateTime fecha, {
    int? duracionMin,
    String? lugar,
    String? notas,
  }) => _api.put(
    '/api/entrenos/$entrenoId',
    _cuerpoEntreno(equipoId, fecha, duracionMin, lugar, notas),
  );

  @override
  Future<void> eliminarEntreno(String entrenoId) =>
      _api.delete('/api/entrenos/$entrenoId');

  @override
  Future<List<Convocatoria>> convocatorias({String? encuentroId}) async =>
      _lista(
        await _api.get('/api/convocatorias', query: {'encuentro': encuentroId}),
      ).map(_snake).map(Convocatoria.fromRow).toList();

  @override
  Future<void> responderConvocatoria(
    String encuentroId,
    String jugadorId,
    bool asiste,
  ) => _api.put('/api/encuentros/$encuentroId/convocatoria/respuesta', {
    'jugadorId': jugadorId,
    'asiste': asiste,
  });

  @override
  Future<void> convocar(
    String encuentroId,
    String equipoId,
    List<String> jugadorIds,
  ) => _api.put('/api/encuentros/$encuentroId/convocatoria', {
    'equipoId': equipoId,
    'jugadores': jugadorIds,
  });

  // ───────── Mis equipos y fichas (familia) ─────────
  @override
  Future<List<MiEquipo>> misEquipos() async =>
      (await _filas('/api/mis-equipos')).map(MiEquipo.fromRow).toList();

  @override
  Future<List<Ficha>> misFichas() async =>
      (await _filas('/api/mis-fichas')).map(Ficha.fromRow).toList();

  @override
  Future<List<JugadorMio>> misJugadoresPorEquipo() async => (await _filas(
    '/api/mis-jugadores-equipo',
  )).map(JugadorMio.fromRow).toList();

  /// Cualquier método todavía sin endpoint en la API.
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    '${invocation.memberName} aún no está migrado a la API .NET',
  );
}
