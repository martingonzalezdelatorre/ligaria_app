import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/routing/rutas.dart';
import '../../core/theme/ligaria_theme.dart';
import '../../core/theme/paleta.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/cabecera.dart';
import '../../core/widgets/estados.dart';
import '../../core/widgets/navegacion.dart';
import '../community/application/comunidad_store.dart';
import '../community/application/scope.dart';
import '../discover/presentation/discover_page.dart';
import '../friends/presentation/friends_page.dart';
import '../home/presentation/home_page.dart';
import '../matches/presentation/matches_page.dart';
import '../notifications/presentation/notifications_page.dart';
import '../profile/presentation/my_profile_page.dart';
import 'acceso_legado.dart';

/// Estructura de la aplicación: cabecera, cinco apartados y navegación adaptada al ancho
/// (inferior en móvil, lateral en tablet y escritorio).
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
    data: LigariaTheme.claro,
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: ComunidadScope(
        store: _store,
        legado: widget.legado,
        cambiarPestana: _ir,
        child: Builder(builder: _cuerpo),
      ),
    ),
  );

  Widget _cuerpo(BuildContext context) {
    final ancho = Bp.esTablet(context);
    final s = context.comunidad;
    final avisosLegado = widget.legado.avisosSinLeer;
    final Widget contenido = switch (s.carga) {
      Carga.cargando => const MarcoPagina(child: Padding(padding: EdgeInsets.only(top: 40), child: LoadingRows())),
      Carga.error => MarcoPagina(child: ErrorState(onReintentar: s.cargar)),
      Carga.listo => IndexedStack(
        index: _indice,
        children: [
          HomePage(activa: _indice == 0),
          const DiscoverPage(),
          const MatchesPage(),
          const FriendsPage(),
          const MyProfilePage(),
        ],
      ),
    };
    final yo = s.carga == Carga.listo ? s.yo.nombre : '';
    return Scaffold(
      backgroundColor: Paleta.crema,
      bottomNavigationBar: ancho ? null : BottomNavigation(indice: _indice, onChanged: _ir),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(color: Paleta.blanco, border: Border(bottom: BorderSide(color: Paleta.linea))),
              child: MarcoPagina(
                child: ListenableBuilder(
                  listenable: Listenable.merge([?avisosLegado]),
                  builder: (context, _) => AppHeader(
                    nombreUsuario: yo,
                    avisos: s.avisosSinLeer + (avisosLegado?.value ?? 0),
                    onNotificaciones: () => Rutas.abrir<void>(context, const NotificacionesPage()),
                    onPerfil: () => _ir(4),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ancho
                  ? Row(
                      children: [
                        SideNavigation(indice: _indice, onChanged: _ir),
                        Expanded(child: contenido),
                      ],
                    )
                  : contenido,
            ),
          ],
        ),
      ),
    );
  }
}
