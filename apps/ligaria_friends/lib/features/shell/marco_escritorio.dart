import 'package:flutter/material.dart';
import '../../core/l10n/textos.dart';
import '../../core/routing/rutas.dart';
import '../../core/theme/ligaria_theme.dart';
import '../../core/theme/paleta.dart';
import '../../core/utils/formato.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/ancho.dart';
import '../../core/widgets/jugador_widgets.dart';
import '../community/application/comunidad_store.dart';
import '../community/application/scope.dart';
import '../matches/presentation/create_match_page.dart';
import '../notifications/presentation/notifications_page.dart';

/// Apartado que se marca en el menú lateral.
enum Destino { inicio, partidos, descubrir, amigos, perfil, crear, grupos, ranking, tienda, mensajes, avisos }

/// Pone el menú lateral junto a [child] en tablet y ordenador; en móvil deja solo el contenido.
/// Lo usan el shell y las pantallas que se abren encima, para no perder el menú al entrar en ellas.
class MarcoEscritorio extends StatelessWidget {
  const MarcoEscritorio({super.key, required this.child, this.destino, this.ajustarAncho = false});
  final Widget child;

  /// Sin indicar, se marca la pestaña abierta.
  final Destino? destino;

  /// Las pantallas anteriores deciden su diseño con el ancho de la ventana: aquí se les da el que
  /// queda libre al lado del menú.
  final bool ajustarAncho;

  @override
  Widget build(BuildContext context) {
    final menu = Bp.esTablet(context);
    final mq = MediaQuery.of(context);
    final completo = Bp.esEscritorio(context);
    var contenido = child;
    if (menu && ajustarAncho) {
      contenido = MediaQuery(
        data: mq.copyWith(
          size: Size(mq.size.width - MenuLateral.anchoDe(completo: completo), mq.size.height),
        ),
        child: child,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (menu)
          Theme(
            data: LigariaTheme.ancho,
            child: MenuLateral(destino: destino, completo: completo),
          ),
        // La clave conserva el estado de la pantalla al cruzar de un tamaño a otro.
        // El recorte evita que los fondos animados pinten encima del menú.
        Expanded(key: const ValueKey('contenido'), child: ClipRect(child: contenido)),
      ],
    );
  }
}

/// Menú verde: completo en ordenador y solo con iconos en tablet.
class MenuLateral extends StatelessWidget {
  const MenuLateral({super.key, this.destino, this.completo = true});
  final Destino? destino;
  final bool completo;

  static double anchoDe({required bool completo}) => completo ? 248 : 84;

  @override
  Widget build(BuildContext context) {
    final scope = ComunidadScope.of(context);
    final s = scope.store;
    final l = scope.legado;
    final activo =
        destino ??
        const [Destino.inicio, Destino.descubrir, Destino.partidos, Destino.amigos, Destino.perfil][scope.pestana];

    // En móvil el menú es un panel que se cierra al elegir.
    void cerrar() => Scaffold.maybeOf(context)?.closeDrawer();
    void ir(int i) {
      cerrar();
      context.irAPestana(i);
    }

    /// Sustituye a lo que haya abierto, para no apilar pantallas.
    void abrir(void Function(BuildContext) f) {
      cerrar();
      Rutas.desdeMenu(context, f);
    }

    Widget item(Destino d, String texto, IconData icono, VoidCallback onTap, {int avisos = 0}) => _Item(
      texto: texto,
      icono: icono,
      activo: d == activo,
      completo: completo,
      avisos: avisos,
      onTap: onTap,
    );

    final listo = s.carga == Carga.listo;
    return Material(
      color: Paleta.verde,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: anchoDe(completo: completo),
          child: Padding(
            padding: EdgeInsets.fromLTRB(completo ? 16 : 12, 28, completo ? 16 : 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Marca(completo: completo),
                const SizedBox(height: 24),
                _Crear(
                  completo: completo,
                  onTap: activo == Destino.crear || !listo
                      ? null
                      : () => abrir((c) => Rutas.abrir<void>(c, const CreateMatchPage(), destino: Destino.crear)),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        item(Destino.inicio, T.navInicio, Icons.home_outlined, () => ir(0)),
                        item(Destino.partidos, T.navPartidos, Icons.sports_tennis_outlined, () => ir(2)),
                        item(Destino.descubrir, T.navDescubrir, Icons.search, () => ir(1)),
                        item(Destino.amigos, T.navAmigos, Icons.people_outline, () => ir(3)),
                        if (l.grupos case final f?) item(Destino.grupos, 'Grupos', Icons.shield_outlined, () => abrir(f)),
                        if (l.ranking case final f?) item(Destino.ranking, 'Ranking', Icons.leaderboard_outlined, () => abrir(f)),
                        if (l.store case final f?) item(Destino.tienda, 'Tienda', Icons.storefront_outlined, () => abrir(f)),
                        if (l.mensajes case final f?) item(Destino.mensajes, 'Mensajes', Icons.chat_bubble_outline, () => abrir(f)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: Listenable.merge([?l.avisosSinLeer]),
                  builder: (context, _) => item(
                    Destino.avisos,
                    'Notificaciones',
                    Icons.notifications_none_rounded,
                    () => abrir((c) => Rutas.abrir<void>(c, const NotificacionesPage(), destino: Destino.avisos)),
                    avisos: s.avisosSinLeer + (l.avisosSinLeer?.value ?? 0),
                  ),
                ),
                if (listo)
                  _Ficha(completo: completo, activo: activo == Destino.perfil, store: s, onTap: () => ir(4)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Marca extends StatelessWidget {
  const _Marca({required this.completo});
  final bool completo;

  @override
  Widget build(BuildContext context) {
    final base = Ancho.texto(completo ? 20 : 20, color: Colors.white, alto: 1.2);
    return Semantics(
      label: 'Ligaria Friends',
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: completo ? 16 : 0),
        child: completo
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    style: base.copyWith(letterSpacing: -.4),
                    children: const [
                      TextSpan(text: T.marca, style: TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: ' ${T.marcaSub}'),
                    ],
                  ),
                ),
              )
            : Text('L', textAlign: TextAlign.center, style: base.copyWith(fontWeight: FontWeight.w800)),
      ),
    );
  }
}

class _Crear extends StatelessWidget {
  const _Crear({required this.completo, required this.onTap});
  final bool completo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Ayuda(
    texto: completo ? null : T.crearPartido,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: Paleta.terracota,
        foregroundColor: Ancho.sobreNaranja,
        disabledBackgroundColor: Ancho.verdeOscuro,
        disabledForegroundColor: Colors.white70,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: Ancho.texto(14, peso: FontWeight.w700, alto: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add, size: 22),
          if (completo) ...[
            const SizedBox(width: 8),
            const Flexible(child: Text(T.crearPartido, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ],
      ),
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item({
    required this.texto,
    required this.icono,
    required this.activo,
    required this.completo,
    required this.onTap,
    this.avisos = 0,
  });
  final String texto;
  final IconData icono;
  final bool activo, completo;
  final int avisos;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = activo ? Paleta.verde : Colors.white;
    final dibujo = Icon(icono, size: 22, color: color);
    final numero = avisos > 99 ? '99+' : '$avisos';
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: activo,
        label: avisos > 0 ? '$texto, $avisos sin leer' : texto,
        excludeSemantics: true,
        onTap: onTap,
        child: _Ayuda(
          texto: completo ? null : texto,
          child: Material(
            color: activo ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              // Mismo blanco activo o no: el resalte conserva su opacidad al cambiar de color.
              hoverColor: Colors.white.withValues(alpha: .1),
              focusColor: Colors.white.withValues(alpha: .2),
              child: SizedBox(
                height: 44,
                child: completo
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            dibujo,
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                texto,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Ancho.texto(14, peso: activo ? FontWeight.w600 : FontWeight.w500, color: color, alto: 1.2),
                              ),
                            ),
                            if (avisos > 0) _Contador(numero),
                          ],
                        ),
                      )
                    : Center(
                        child: Badge(
                          isLabelVisible: avisos > 0,
                          label: Text(numero),
                          backgroundColor: Paleta.terracota,
                          textColor: Ancho.sobreNaranja,
                          child: dibujo,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Contador extends StatelessWidget {
  const _Contador(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 24),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(color: Paleta.terracota, borderRadius: BorderRadius.circular(12)),
    child: Text(
      texto,
      textAlign: TextAlign.center,
      style: Ancho.texto(13, peso: FontWeight.w700, color: Ancho.sobreNaranja, alto: 1.25),
    ),
  );
}

class _Ficha extends StatelessWidget {
  const _Ficha({required this.completo, required this.activo, required this.store, required this.onTap});
  final bool completo, activo;
  final ComunidadStore store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final yo = store.yo;
    final color = activo ? Paleta.verde : Colors.white;
    final avatar = PlayerAvatar(
      nombre: yo.nombre,
      fotoUrl: yo.fotoUrl,
      tam: 40,
      fondo: activo ? Paleta.verde : Colors.white,
      tinta: activo ? Colors.white : Paleta.verde,
    );
    return Semantics(
      button: true,
      selected: activo,
      label: 'Tu perfil, ${yo.nombre}',
      excludeSemantics: true,
      onTap: onTap,
      child: _Ayuda(
        texto: completo ? null : 'Tu perfil',
        child: Material(
          color: activo ? Colors.white : Ancho.verdeOscuro,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            hoverColor: Colors.white.withValues(alpha: .1),
            focusColor: Colors.white.withValues(alpha: .2),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 10, horizontal: completo ? 14 : 0),
              child: completo
                  ? Row(
                      children: [
                        avatar,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                yo.nombre,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Ancho.texto(13, peso: FontWeight.w700, color: color, alto: 1.35),
                              ),
                              Text(
                                '${Formato.deporte(yo.deporte)}, nivel ${Formato.nivel(yo.nivel)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Ancho.texto(13, color: color, alto: 1.35),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Center(child: avatar),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ayuda al pasar el ratón cuando solo se ve el icono.
class _Ayuda extends StatelessWidget {
  const _Ayuda({required this.texto, required this.child});
  final String? texto;
  final Widget child;

  @override
  Widget build(BuildContext context) => texto == null ? child : Tooltip(message: texto, child: child);
}
