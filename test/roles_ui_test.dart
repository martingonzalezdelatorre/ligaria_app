// Batería de UI por rol: cada rol de la app abre su área con las secciones correctas, sin errores,
// en móvil y en escritorio, y NO ve secciones de otros roles.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_app/core/auth.dart';
import 'package:ligaria_app/data/liga_repository.dart';
import 'package:ligaria_app/data/models.dart';
import 'package:ligaria_app/features/home/home_page.dart';

class _Auth implements AuthRepository {
  _Auth(this.perts);
  final List<Pertenencia> perts;
  @override
  String? get userId => 'u1';
  @override
  String? get email => 'rol@x.es';
  @override
  Stream<String?> get cambios => const Stream.empty();
  @override
  Stream<void> get recuperacion => const Stream.empty();
  @override
  Future<void> iniciarSesion(String email, String password) async {}
  @override
  Future<void> enviarRecuperacion(String email) async {}
  @override
  Future<void> cerrarSesion() async {}
  @override
  Future<void> cambiarPassword(String nueva) async {}
  @override
  Future<List<Pertenencia>> misPertenencias() async => perts;
}

/// Repositorio con datos mínimos pero coherentes para que todas las pantallas se pinten.
class _Ligas implements LigaRepository {
  @override
  Future<List<Liga>> misLigas() async =>
      const [Liga(id: 'l1', nombre: 'Liga Infantil', estado: 'en_curso', deporte: 'Tenis', deporteId: 'TENIS', tipo: 'ENTRE_ESCUELAS')];
  @override
  Future<List<MiEquipo>> misEquipos() async => const [
        MiEquipo(equipoId: 'q1', equipo: 'Norte Rojo', escuelaId: 'e1', escuela: 'Club Norte', rol: 'entrenador', ligaId: 'l1', liga: 'Liga Infantil'),
      ];
  @override
  Future<List<EncuentroVista>> encuentros(String ligaId) async => const [];
  @override
  Future<List<Descanso>> descansos(String ligaId) async => const [];
  @override
  Future<List<FilaClasificacion>> clasificacion(String ligaId) async => const [];
  @override
  Future<List<Ficha>> misFichas() async => const [];
  @override
  Future<List<Jugador>> jugadores(String equipoId) async => const [];
  @override
  Future<DetalleEncuentro> detalleEncuentro(String encuentroId) async => const DetalleEncuentro(partidos: []);
  @override
  Future<void> registrarResultado(String encuentroId, Map<String, dynamic> resultado) async {}
  @override
  Future<List<JugadorLite>> jugadoresOrg(String orgId) async => const [];
  @override
  Future<void> crearJugador(String orgId, String nombre, String apellidos, DateTime fechaNacimiento) async {}
  @override
  Future<List<EquipoLite>> equipos(String orgId) async => const [];
  @override
  Future<void> crearEquipo(String orgId, String nombre, String deporteId) async {}
  @override
  Future<void> anadirJugador(String equipoId, String jugadorId) async {}
  @override
  Future<void> asignarEntrenador(String equipoId, String usuarioId) async {}
  @override
  Future<List<UsuarioEscuela>> usuarios(String orgId) async => const [];
  @override
  Future<void> invitar(String orgId, String email, Rol rol, {String? jugadorId}) async {}
  @override
  Future<List<LigaAbierta>> ligasAbiertas() async => const [];
  @override
  Future<void> inscribirEquipo(String ligaId, String equipoId) async {}
  @override
  Future<List<Deporte>> deportes() async => deportesDisponibles;
  @override
  Future<List<Liga>> ligasOrganizadas(String orgId) async => const [];
  @override
  Future<void> crearLiga({
    required String orgId, required String deporteId, required String nombre, required String tipo,
    DateTime? fechaInicio, DateTime? fechaFin,
  }) async {}
  @override
  Future<void> editarLiga(String ligaId, {required String nombre, DateTime? fechaInicio, DateTime? fechaFin}) async {}
  @override
  Future<void> publicarLiga(String ligaId) async {}
  @override
  Future<int> generarCalendario(String ligaId, {DateTime? inicio, int diasEntreJornadas = 7, int vueltas = 1}) async => 0;
  @override
  Future<List<OrganizacionAdmin>> organizaciones() async => const [];
  @override
  Future<void> crearOrganizacion(String nombre, String tipo, {String? ciudad}) async {}
}

Future<void> abrir(WidgetTester t, List<Pertenencia> perts, {Size tam = const Size(390, 844)}) async {
  t.view.physicalSize = tam;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(_Auth(perts)),
      ligaRepositoryProvider.overrideWithValue(_Ligas()),
      sesionProvider.overrideWith((ref) => Stream.value('u1')),
    ],
    child: const MaterialApp(home: HomePage()),
  ));
  for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 400)); }
}

const _n = 'Club Norte';
const roles = <String, ({Pertenencia p, List<String> ve, List<String> noVe})>{
  'superadmin': (
    p: Pertenencia(escuelaId: null, escuela: null, rol: Rol.superadmin),
    ve: ['Organizaciones', 'Ligas'],
    noVe: ['Mis equipos', 'Usuarios', 'Mi ficha', 'Próxima jornada']
  ),
  'adminEscuela': (
    p: Pertenencia(escuelaId: 'e1', escuela: _n, rol: Rol.adminEscuela, orgTipo: 'ESCUELA'),
    ve: ['Usuarios', 'Jugadores y tutores', 'Equipos', 'Ligas', 'Mis ligas'],
    noVe: ['Organizaciones', 'Mi ficha', 'Próxima jornada']
  ),
  'organizadorLiga': (
    p: Pertenencia(escuelaId: 'e1', escuela: _n, rol: Rol.organizadorLiga, orgTipo: 'ESCUELA'),
    ve: [],
    noVe: ['Usuarios', 'Organizaciones', 'Mi ficha', 'Próxima jornada']
  ),
  'entrenador': (
    p: Pertenencia(escuelaId: 'e1', escuela: _n, rol: Rol.entrenador, orgTipo: 'ESCUELA'),
    ve: ['Mis equipos', 'Próxima jornada'],
    noVe: ['Usuarios', 'Organizaciones', 'Jugadores y tutores', 'Mi ficha']
  ),
  'alumno': (
    p: Pertenencia(escuelaId: 'e1', escuela: _n, rol: Rol.alumno, orgTipo: 'ESCUELA'),
    ve: ['Liga', 'Mi ficha'],
    noVe: ['Usuarios', 'Organizaciones', 'Mis equipos', 'Próxima jornada']
  ),
  'tutor': (
    p: Pertenencia(escuelaId: 'e1', escuela: _n, rol: Rol.tutor, orgTipo: 'ESCUELA'),
    ve: ['Liga', 'Mi ficha'],
    noVe: ['Usuarios', 'Organizaciones', 'Mis equipos', 'Próxima jornada']
  ),
};

const _cortas = {'Jugadores y tutores': 'Personas', 'Mis ligas': 'Organizar'};

void main() {
  for (final entrada in roles.entries) {
    for (final (nombre, tam) in [('móvil', const Size(390, 844)), ('escritorio', const Size(1366, 800))]) {
      testWidgets('${entrada.key} · $nombre: abre su área sin errores y solo con sus secciones', (t) async {
        await abrir(t, [entrada.value.p], tam: tam);
        expect(tester(t), isNull, reason: 'excepción al pintar el área');
        for (final s0 in entrada.value.ve) {
          // En móvil la barra inferior usa etiquetas abreviadas.
          final s = nombre == 'móvil' ? (_cortas[s0] ?? s0) : s0;
          expect(find.text(s), findsWidgets, reason: 'debería ver la sección «$s»');
        }
        for (final s in entrada.value.noVe) {
          expect(find.text(s), findsNothing, reason: 'NO debería ver la sección «$s»');
        }
      });
    }
  }

  testWidgets('organizador de ayuntamiento: el área se titula «Ayuntamiento»', (t) async {
    await abrir(t, const [Pertenencia(escuelaId: 'a1', escuela: 'Ayto Ejemplo', rol: Rol.organizadorLiga, orgTipo: 'AYUNTAMIENTO')],
        tam: const Size(1366, 800));
    expect(tester(t), isNull);
    expect(find.textContaining('Ayuntamiento'), findsWidgets);
  });

  // ── Ligaria Friends: organizador independiente de un grupo de amigos ──
  const friends = Pertenencia(escuelaId: 'g1', escuela: 'Pádel del jueves', rol: Rol.organizadorLiga, orgTipo: 'GRUPO_AMIGOS');
  for (final (nombre, tam) in [('móvil', const Size(390, 844)), ('escritorio', const Size(1366, 800)), ('320 px', const Size(320, 640))]) {
    testWidgets('Friends · $nombre: el organizador de un grupo de amigos abre su área sin errores', (t) async {
      await abrir(t, const [friends], tam: tam);
      expect(tester(t), isNull, reason: 'excepción al pintar el área Friends');
      // solo gestiona ligas: no ve secciones de escuela, de plataforma ni de jugadores
      for (final s in ['Usuarios', 'Organizaciones', 'Jugadores y tutores', 'Equipos', 'Mi ficha', 'Próxima jornada', 'Ayuntamiento']) {
        expect(find.text(s), findsNothing, reason: 'NO debería ver «$s»');
      }
    });
  }

  test('Friends · un grupo de amigos solo ofrece el tipo de liga «Entre amigos»', () {
    expect(tiposCompeticionDe('GRUPO_AMIGOS').map((t) => t.codigo), ['AMIGOS']);
    expect(tiposCompeticionDe('AYUNTAMIENTO').map((t) => t.codigo), ['MUNICIPAL']);
    expect(tiposCompeticionDe('ESCUELA').map((t) => t.codigo), ['ENTRE_ESCUELAS', 'ESCUELA']);
    expect(etiquetaTipoOrg('GRUPO_AMIGOS'), 'Grupo de amigos');
  });

  test('Friends · un organizador de amigos tiene una única área («Organización») y no la de ayuntamiento', () {
    final areas = areasDe(const [friends]);
    expect(areas.map((a) => a.titulo), ['Organización']);
    expect(areas.single.subtitulo, 'Pádel del jueves');
  });

  testWidgets('persona con varios roles (entrenador + tutor + admin): menú lateral con todas sus áreas', (t) async {
    await abrir(t, [roles['entrenador']!.p, roles['tutor']!.p, roles['adminEscuela']!.p], tam: const Size(1366, 800));
    expect(tester(t), isNull);
    expect(find.textContaining('Mi liga'), findsWidgets);
    expect(find.textContaining('Entrenador'), findsWidgets);
    expect(find.textContaining('Escuela'), findsWidgets);
    // cambiar de área
    await t.tap(find.textContaining('Entrenador').first);
    for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 400)); }
    expect(find.text('Mis equipos'), findsWidgets);
    expect(tester(t), isNull);
  });

  testWidgets('cuenta sin organización: mensaje de ayuda y ninguna área', (t) async {
    await abrir(t, const []);
    expect(find.textContaining('no está asociada a ninguna organización'), findsOneWidget);
  });

  testWidgets('pantalla muy estrecha (320 px) no desborda en ningún rol', (t) async {
    for (final e in roles.values) {
      await abrir(t, [e.p], tam: const Size(320, 640));
      expect(tester(t), isNull, reason: 'desbordamiento a 320 px con ${e.p.rol}');
    }
  });
}

dynamic tester(WidgetTester t) => t.takeException();
