import 'dart:async';
import 'core/deporte.dart';

import 'package:flutter/material.dart';
import 'package:ligaria_notificaciones/ligaria_notificaciones.dart' show NotificacionesServicio;
import 'package:ligaria_ui/ligaria_ui.dart';
import 'core/api.dart';
import 'core/config.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/idioma.dart';
import 'core/invitacion.dart';
import 'core/routing/transicion.dart';
import 'core/notificaciones.dart';
import 'features/auth/api_auth.dart';
import 'features/auth/registro_page.dart';
import 'features/auth/auth_repositorio.dart';
import 'features/auth/login_page.dart';
import 'features/auth/nueva_password_page.dart';
import 'features/jugador/amistosos/amistosos_repositorio.dart';
import 'features/jugador/amistosos/api_amistosos.dart';
import 'features/jugador/ajustes/api_ajustes.dart';
import 'features/jugador/estadisticas/api_estadisticas.dart';
import 'features/jugador/grupos/api_grupos.dart';
import 'features/jugador/jugador_shell.dart';
import 'features/jugador/ligas/api_confirmacion.dart';
import 'features/jugador/ligas/api_ligas.dart';
import 'features/jugador/ligas/api_marcador.dart';
import 'features/jugador/ranking/api_ranking.dart';
import 'features/jugador/social/api_social.dart';
import 'features/jugador/store/api_store.dart';
import 'features/jugador/store/store_repositorio.dart';
import 'features/tienda/api_tienda.dart';
import 'features/tienda/tienda_repositorio.dart';
import 'features/tienda/tienda_shell.dart';
import 'features/jugador/grupos/grupos_repositorio.dart';
import 'features/jugador/ligas/confirmacion_repositorio.dart';
import 'features/jugador/ligas/ligas_repositorio.dart';
import 'features/jugador/ligas/marcador_repositorio.dart';
import 'features/jugador/ajustes/ajustes_repositorio.dart';
import 'features/jugador/estadisticas/estadisticas_repositorio.dart';
import 'features/jugador/ranking/ranking_repositorio.dart';
import 'features/jugador/social/social_repositorio.dart';

/// Acento propio de Friends; el resto del estilo viene de `ligaria_ui`.
const acentoFriends = Color(0xFF8B5CF6);

/// Lo fija `main()` si la app se abrió desde el enlace de recuperación (`?email=…&token=…`).
bool recuperacionInicial = false;

/// Cliente de la API de la sesión actual; `null` en modo demo.
ApiClient? apiActual;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Pantalla de carga inmediata mientras se inicializan idioma, sesión y repositorios.
  runApp(const AppCargaInicial(nombre: 'Ligaria Friends', acento: acentoFriends));
  final AuthRepositorio auth;
  final GruposRepositorio grupos;
  final LigasRepositorio ligas;
  final AmistososRepositorio amistosos;
  await Invitacion.cargar();
  await IdiomaControl.instancia.cargar();
  if (!AppConfig.demo) {
    final api = ApiClient();
    await api.cargar();
    apiActual = api;
    final apiAuth = ApiAuth(api);
    // Enlace del correo de «recuperar contraseña»: la app se abre con ?email=…&token=… y pide la contraseña nueva.
    final q = Uri.base.queryParameters;
    if ((q['email'] ?? '').isNotEmpty && (q['token'] ?? '').isNotEmpty) {
      apiAuth.abrirEnlaceRecuperacion(q['email']!, q['token']!);
      recuperacionInicial = true;
    }
    auth = apiAuth;
    grupos = ApiGrupos(api);
    ligas = ApiLigas(api);
    amistosos = ApiAmistosos(api);
    MarcadorRepositorio.instancia = ApiMarcador(api);
    ConfirmacionRepositorio.instancia = ApiConfirmacion(api);
    StoreRepositorio.instancia = ApiStore(api);
    TiendaRepositorio.instancia = ApiTienda(api);
    RankingRepositorio.instancia = ApiRanking(api);
    EstadisticasRepositorio.instancia = ApiEstadisticas(api);
    AjustesRepositorio.instancia = ApiAjustes(api);
    SocialRepositorio.instancia = ApiSocial(api);
  } else {
    // Modo demo (demo@ligaria.es / demo1234): en memoria y con datos de ejemplo.
    auth = AuthDemo();
    grupos = GruposDemo();
    ligas = LigasDemo();
    amistosos = AmistososDemo(grupos);
    await sembrarDemo(grupos, amistosos);
  }
  await DeporteControl.instancia.cargar();
  runApp(
    LigariaFriendsApp(
      auth: auth,
      grupos: grupos,
      ligas: ligas,
      amistosos: amistosos,
    ),
  );
}

/// Datos de ejemplo del modo demo: un grupo con amigos y dos amistosos (uno ya jugado).
Future<void> sembrarDemo(
  GruposRepositorio grupos,
  AmistososRepositorio amistosos,
) async {
  await grupos.crear(
    nombre: 'Pádel de los viernes',
    descripcion: 'Partidos entre amigos',
  );
  final g = (await grupos.misGrupos()).first;
  await amistosos.crear(
    grupoId: g.id,
    deporte: Deporte.padel,
    local: const ['u0', 'u1'],
    visitante: const ['u2', 'u3'],
    setsParaGanar: 2,
    lugar: 'Club de pádel',
  );
  await amistosos.crear(
    deporte: Deporte.padel, // sin grupo: entre amigos
    local: const ['u0'],
    visitante: const ['u9'],
    setsParaGanar: 2,
  );
  final lista = await amistosos.amistosos(g.id);
  await amistosos.registrarResultado(lista.first.id, const [
    [6, 3],
    [6, 4],
  ]);
}

class LigariaFriendsApp extends StatelessWidget {
  const LigariaFriendsApp({
    super.key,
    required this.auth,
    required this.grupos,
    required this.ligas,
    required this.amistosos,
  });
  final AuthRepositorio auth;
  final GruposRepositorio grupos;
  final LigasRepositorio ligas;
  final AmistososRepositorio amistosos;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Locale>(
    valueListenable: IdiomaControl.instancia,
    builder: (context, locale, _) => MaterialApp(
      title: 'Ligaria Friends',
      debugShowCheckedModeBanner: false,
      theme: temaClaro(acento: acentoFriends).copyWith(pageTransitionsTheme: TransicionLigaria.tema),
      darkTheme: temaOscuro(acento: acentoFriends),
      themeMode: ThemeMode.light,
      locale: locale,
      supportedLocales: AppL10n.supportedLocales,
      localizationsDelegates: const [
        AppL10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: _Raiz(
        auth: auth,
        grupos: grupos,
        ligas: ligas,
        amistosos: amistosos,
      ),
    ),
  );
}

/// Muestra el login hasta que hay sesión; después, el inicio. Si el usuario llega desde el enlace
/// de recuperación, primero le pide la contraseña nueva.
class _Raiz extends StatefulWidget {
  const _Raiz({
    required this.auth,
    required this.grupos,
    required this.ligas,
    required this.amistosos,
  });
  final AuthRepositorio auth;
  final GruposRepositorio grupos;
  final LigasRepositorio ligas;
  final AmistososRepositorio amistosos;
  @override
  State<_Raiz> createState() => _RaizState();
}

class _RaizState extends State<_Raiz> {
  late bool _recuperando = recuperacionInicial;
  late final StreamSubscription<void> _sub;

  void _terminar() {
    recuperacionInicial = false;
    setState(() => _recuperando = false);
  }

  @override
  void initState() {
    super.initState();
    _sub = widget.auth.recuperacion.listen(
      (_) => setState(() => _recuperando = true),
    );
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_recuperando) {
      return NuevaPasswordPage(auth: widget.auth, onTerminar: _terminar);
    }
    return StreamBuilder<bool>(
      stream: widget.auth.sesion,
      initialData: widget.auth.haySesion,
      builder: (context, snap) => (snap.data ?? false)
          ? _SegunPerfil(
              auth: widget.auth,
              grupos: widget.grupos,
              ligas: widget.ligas,
              amistosos: widget.amistosos,
            )
          : _AbrirRegistro(auth: widget.auth),
    );
  }
}

/// Con sesión: según el perfil de la cuenta, entra al flujo Jugador o al de Tienda.
class _SegunPerfil extends StatefulWidget {
  const _SegunPerfil({
    required this.auth,
    required this.grupos,
    required this.ligas,
    required this.amistosos,
  });
  final AuthRepositorio auth;
  final GruposRepositorio grupos;
  final LigasRepositorio ligas;
  final AmistososRepositorio amistosos;
  @override
  State<_SegunPerfil> createState() => _SegunPerfilState();
}

class _SegunPerfilState extends State<_SegunPerfil> {
  NotificacionesServicio? _notificaciones;
  late final Future<TipoCuenta> _tipo = _cargar();

  Future<TipoCuenta> _cargar() async {
    final api = apiActual;
    if (api != null) _notificaciones = await crearServicioNotificaciones(api);
    return widget.auth.tipoCuenta();
  }

  @override
  void dispose() {
    final n = _notificaciones;
    if (n != null) unawaited(n.liberar());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<TipoCuenta>(
    future: _tipo,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const PantallaCarga(nombre: 'Ligaria Friends');
      }
      if (snap.data == TipoCuenta.tienda) {
        return TiendaShell(
          repo: TiendaRepositorio.instancia,
          onSalir: widget.auth.cerrarSesion,
          notificaciones: _notificaciones,
        );
      }
      return _UnirseAlEntrar(
        auth: widget.auth,
        grupos: widget.grupos,
        ligas: widget.ligas,
        amistosos: widget.amistosos,
        notificaciones: _notificaciones,
        onSalir: widget.auth.cerrarSesion,
      );
    },
  );
}

/// Sin sesión: login; si se llegó por un enlace de invitación, abre directamente el registro.
class _AbrirRegistro extends StatefulWidget {
  const _AbrirRegistro({required this.auth});
  final AuthRepositorio auth;
  @override
  State<_AbrirRegistro> createState() => _AbrirRegistroState();
}

class _AbrirRegistroState extends State<_AbrirRegistro> {
  @override
  void initState() {
    super.initState();
    if (Invitacion.pendiente != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RegistroPage(auth: widget.auth, invitado: true),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => LoginPage(auth: widget.auth);
}

/// Con sesión: si hay una invitación pendiente, entra al grupo antes de mostrar el inicio.
class _UnirseAlEntrar extends StatefulWidget {
  const _UnirseAlEntrar({
    required this.auth,
    required this.grupos,
    required this.ligas,
    required this.amistosos,
    required this.onSalir,
    this.notificaciones,
  });
  final AuthRepositorio auth;
  final GruposRepositorio grupos;
  final LigasRepositorio ligas;
  final AmistososRepositorio amistosos;
  final VoidCallback onSalir;
  final NotificacionesServicio? notificaciones;
  @override
  State<_UnirseAlEntrar> createState() => _UnirseAlEntrarState();
}

class _UnirseAlEntrarState extends State<_UnirseAlEntrar> {
  late final Future<String?> _union = _unirse();

  Future<String?> _unirse() async {
    final codigo = Invitacion.pendiente;
    if (codigo == null) return null;
    try {
      await widget.grupos.unirse(codigo, invitador: Invitacion.invitador);
      await Invitacion.limpiar();
      return l10nActual.yaEstasEnGrupo;
    } on GruposException catch (e) {
      await Invitacion.limpiar();
      return e.mensaje;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _union,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const PantallaCarga(nombre: 'Ligaria Friends');
      }
      final aviso = snap.data;
      if (aviso != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) avisar(context, aviso);
        });
      }
      return JugadorShell(
        auth: widget.auth,
        grupos: widget.grupos,
        ligas: widget.ligas,
        amistosos: widget.amistosos,
        onSalir: widget.onSalir,
        notificaciones: widget.notificaciones,
      );
    },
  );
}
