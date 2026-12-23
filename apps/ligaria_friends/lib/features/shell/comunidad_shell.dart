import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/routing/rutas.dart';
import '../../core/routing/transicion.dart';
import '../../core/theme/ligaria_theme.dart';
import '../../core/theme/paleta.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/cabecera.dart';
import '../../core/widgets/estados.dart';
import '../../core/widgets/navegacion.dart';
import '../community/application/comunidad_store.dart';
import '../community/application/scope.dart';
import '../discover/presentation/discover_ancha.dart';
import '../friends/presentation/friends_ancha.dart';
import '../home/presentation/home_ancha.dart';
import '../matches/presentation/create_match_page.dart';
import '../matches/presentation/matches_ancha.dart';
import '../notifications/presentation/notifications_page.dart';
import '../profile/presentation/my_profile_page.dart';
import 'acceso_legado.dart';
import 'marco_escritorio.dart';

/// Estructura de la aplicación. Las pantallas son las mismas en todos los tamaños: en tablet y
/// ordenador, junto al menú lateral; en móvil, con cabecera, barra inferior y el menú en un panel.
class ComunidadShell extends StatefulWidget {
  const ComunidadShell({super.key, this.store, this.legado = const AccesoLegado()});

  /// Si no se inyecta, el shell crea (y libera) el suyo con datos de demostración.
  final ComunidadStore? store;
  final AccesoLegado legado;

  @override
  State<ComunidadShell> createState() => _ComunidadShellState();
}

class _ComunidadShellState extends State<ComunidadShell> {
  late final ComunidadStore _store = widget.store ?? ComunidadStore();
  int _indice = 0;

  @override
  void initState() {
    super.initState();
    if (widget.store == null) _store.cargar();
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  void _ir(int i) => setState(() => _indice = i);

  @override
  Widget build(BuildContext context) => Theme(
    data: LigariaTheme.para(context),
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      // En móvil la barra de estado queda sobre la cabecera verde.
      value: Bp.esTablet(context) ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: ComunidadScope(
        store: _store,
        legado: widget.legado,
        cambiarPestana: _ir,
        pestana: _indice,
        child: Builder(builder: _cuerpo),
      ),
    ),
  );

  Widget _cuerpo(BuildContext context) {
    final ancho = Bp.esTablet(context);
    final s = context.comunidad;
    final listo = s.carga == Carga.listo;
    final Widget contenido = switch (s.carga) {
      Carga.cargando => const MarcoPagina(child: Padding(padding: EdgeInsets.only(top: 40), child: LoadingRows())),
      Carga.error => MarcoPagina(child: ErrorState(onReintentar: s.cargar)),
      Carga.listo => ApartadosSuaves(
        indice: _indice,
        children: const [HomeAncha(), DiscoverAncha(), MatchesAncha(), FriendsAncha(), MyProfilePage()],
      ),
    };
    return Scaffold(
      drawer: ancho
          ? null
          : const Drawer(
              width: 280,
              backgroundColor: Paleta.verde,
              shape: RoundedRectangleBorder(),
              child: MenuLateral(),
            ),
      bottomNavigationBar: ancho
          ? null
          : BottomNavigation(
              indice: _indice,
              onChanged: _ir,
              onCrear: listo
                  ? () => Rutas.abrir<void>(context, const CreateMatchPage(), destino: Destino.crear)
                  : null,
            ),
      body: MarcoEscritorio(
        child: Column(
          children: [
            if (!ancho) _cabecera(s, listo ? s.yo.nombre : ''),
            Expanded(
              key: const ValueKey('apartado'),
              child: SafeArea(top: ancho, bottom: false, left: !ancho, child: contenido),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cabecera(ComunidadStore s, String yo) {
    final avisosLegado = widget.legado.avisosSinLeer;
    return Material(
      color: Paleta.verde,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(left: 6, right: 16),
          child: ListenableBuilder(
            listenable: Listenable.merge([?avisosLegado]),
            builder: (context, _) => AppHeader(
              nombreUsuario: yo,
              avisos: s.avisosSinLeer + (avisosLegado?.value ?? 0),
              onMenu: () => Scaffold.of(context).openDrawer(),
              onNotificaciones: () =>
                  Rutas.abrir<void>(context, const NotificacionesPage(), destino: Destino.avisos),
              onPerfil: () => _ir(4),
            ),
          ),
        ),
      ),
    );
  }
}
