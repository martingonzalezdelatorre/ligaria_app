import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';

/// Una entrada del menú: un área de trabajo (con la escuela u organización como subtítulo).
class EntradaMenu {
  const EntradaMenu({
    required this.icono,
    required this.titulo,
    this.subtitulo,
  });
  final IconData icono;
  final String titulo;
  final String? subtitulo;
}

/// Acción fija al pie del menú (ayuda, mi cuenta…). [detalle] es una segunda línea opcional (el correo).
class AccionMenu {
  const AccionMenu({
    required this.icono,
    required this.etiqueta,
    required this.onTap,
    this.detalle,
    this.clave,
  });
  final IconData icono;
  final String etiqueta;
  final String? detalle;
  final VoidCallback onTap;
  final Key? clave;
}

/// Texto e iconos del panel: oscuros sobre el panel blanco (paleta plana), blancos sobre el degradado.
Color _sobrePanel(BuildContext c, double alfa) =>
    (esPlana(c) ? PaletaClara.de(c).tinta : Colors.white).withValues(
      alpha: alfa,
    );

/// Menú lateral de escritorio / web: un panel flotante con la marca, las áreas como tarjetas y, al pie,
/// ayuda y cuenta. Con [extendido] muestra iconos y textos; sin él, solo los iconos (con tooltip).
class MenuLateral extends StatelessWidget {
  const MenuLateral({
    super.key,
    required this.entradas,
    required this.seleccionada,
    required this.onSeleccion,
    required this.extendido,
    this.campana,
    this.acciones = const [],
  });
  final List<EntradaMenu> entradas;
  final int seleccionada;
  final ValueChanged<int> onSeleccion;
  final bool extendido;

  /// Campana de notificaciones (se oculta si es null).
  final Widget? campana;
  final List<AccionMenu> acciones;

  static const _anchoExtendido = 272.0;
  static const _anchoCompacto = 88.0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final plana = esPlana(context);
    final radio = BorderRadius.circular(plana ? 0 : 28);
    final arriba = Color.lerp(cs.primary, Colors.black, .38)!;
    final abajo = Color.lerp(cs.primary, Colors.black, .72)!;
    return Padding(
      padding: plana
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(12, 12, 0, 12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: extendido ? _anchoExtendido : _anchoCompacto,
        decoration: plana
            ? BoxDecoration(
                color: Colors.white,
                border: Border(right: BorderSide(color: cs.outlineVariant)),
              )
            : BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [arriba, abajo],
                ),
                borderRadius: radio,
                border: Border.all(color: Colors.white.withValues(alpha: .08)),
                boxShadow: [
                  BoxShadow(
                    color: arriba.withValues(alpha: .35),
                    blurRadius: 34,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
        child: ClipRRect(
          borderRadius: radio,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _cabecera(context),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    extendido ? 12 : 10,
                    4,
                    extendido ? 12 : 10,
                    8,
                  ),
                  children: [
                    for (var i = 0; i < entradas.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: ItemMenu(
                          key: Key('menu-area-$i'),
                          icono: entradas[i].icono,
                          titulo: entradas[i].titulo,
                          subtitulo: entradas[i].subtitulo,
                          seleccionado: i == seleccionada,
                          compacto: !extendido,
                          sobreOscuro: !plana,
                          onTap: () => onSeleccion(i),
                        ),
                      ),
                  ],
                ),
              ),
              if (acciones.isNotEmpty) _pie(context),
            ],
          ),
        ),
      ),
    );
  }

  /// La campana hereda el color claro del panel oscuro.
  Widget? _campanaClara(BuildContext context) => campana == null
      ? null
      : IconButtonTheme(
          data: IconButtonThemeData(
            style: IconButton.styleFrom(
              foregroundColor: _sobrePanel(context, .9),
            ),
          ),
          child: campana!,
        );

  Widget _cabecera(BuildContext context) {
    final tema = Theme.of(context);
    if (!extendido) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 12),
        child: Column(
          children: [
            const LogoLigaria(tam: 42),
            if (campana != null) ...[
              const SizedBox(height: 10),
              _campanaClara(context)!,
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 10, 12),
      child: Row(
        children: [
          const LogoLigaria(tam: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Ligaria',
              style: tema.textTheme.titleLarge?.copyWith(
                color: _sobrePanel(context, 1),
                fontWeight: FontWeight.w900,
                letterSpacing: -.6,
              ),
            ),
          ),
          ?_campanaClara(context),
        ],
      ),
    );
  }

  Widget _pie(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: _sobrePanel(context, .12))),
      ),
      padding: EdgeInsets.fromLTRB(
        extendido ? 12 : 10,
        10,
        extendido ? 12 : 10,
        12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final a in acciones)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: extendido
                  ? _AccionExtendida(accion: a)
                  : Tooltip(
                      message: a.etiqueta,
                      child: IconButton(
                        key: a.clave,
                        icon: Icon(a.icono),
                        color: _sobrePanel(context, .85),
                        onPressed: a.onTap,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _AccionExtendida extends StatelessWidget {
  const _AccionExtendida({required this.accion});
  final AccionMenu accion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: accion.clave,
        hoverColor: _sobrePanel(context, .08),
        borderRadius: BorderRadius.circular(16),
        onTap: accion.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: _sobrePanel(context, .08),
                child: Icon(
                  accion.icono,
                  size: 18,
                  color: _sobrePanel(context, .9),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      accion.etiqueta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.labelLarge?.copyWith(
                        color: _sobrePanel(context, 1),
                      ),
                    ),
                    if (accion.detalle != null)
                      Text(
                        accion.detalle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.bodySmall?.copyWith(
                          color: _sobrePanel(context, .62),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entrada de área del menú. La seleccionada se rellena con el degradado de la marca y un ligero brillo;
/// [compacto] deja solo el icono (con tooltip). La usan el menú lateral y el cajón del móvil.
class ItemMenu extends StatelessWidget {
  const ItemMenu({
    super.key,
    required this.icono,
    required this.titulo,
    required this.seleccionado,
    required this.onTap,
    this.subtitulo,
    this.compacto = false,
    this.sobreOscuro = false,
  });
  final IconData icono;
  final String titulo;
  final String? subtitulo;

  /// [sobreOscuro]: se dibuja sobre el panel oscuro del menú lateral (texto blanco, selección en cristal).
  final bool seleccionado, compacto, sobreOscuro;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tema = Theme.of(context).textTheme;
    final claro = Theme.of(context).brightness == Brightness.light;
    final fondo = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        cs.primary,
        Color.lerp(cs.primary, acentoSuaveDe(context), .35)!,
      ],
    );
    final plana = !sobreOscuro && esPlana(context);
    final sobreSeleccion = plana ? cs.primary : cs.onPrimary;
    final texto = sobreOscuro
        ? Colors.white.withValues(alpha: seleccionado ? 1 : .88)
        : (seleccionado ? sobreSeleccion : cs.onSurface);
    final tenue = sobreOscuro
        ? Colors.white.withValues(alpha: seleccionado ? .78 : .58)
        : (seleccionado
              ? sobreSeleccion.withValues(alpha: .8)
              : cs.onSurfaceVariant);
    final cajaColor = sobreOscuro
        ? (seleccionado ? menta : Colors.white.withValues(alpha: .1))
        : (seleccionado
              ? sobreSeleccion.withValues(alpha: plana ? .12 : .2)
              : (claro
                    ? (plana
                          ? cs.surfaceContainerHigh
                          : cs.primaryContainer.withValues(alpha: .65))
                    : cs.surfaceContainerHighest));
    final iconoColor = sobreOscuro
        ? (seleccionado ? tinta : Colors.white.withValues(alpha: .88))
        : (seleccionado
              ? sobreSeleccion
              : (plana ? cs.onSurfaceVariant : cs.primary));
    final caja = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: cajaColor,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icono, size: 21, color: iconoColor),
    );
    final contenido = compacto
        ? Center(child: caja)
        : Row(
            children: [
              caja,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.titleSmall?.copyWith(
                        color: texto,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitulo != null)
                      Text(
                        subtitulo!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.bodySmall?.copyWith(color: tenue),
                      ),
                  ],
                ),
              ),
            ],
          );
    return Semantics(
      button: true,
      selected: seleccionado,
      label: subtitulo == null ? titulo : '$titulo, $subtitulo',
      excludeSemantics: true,
      child: Tooltip(
        message: compacto
            ? (subtitulo == null ? titulo : '$titulo · $subtitulo')
            : '',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            hoverColor: sobreOscuro
                ? Colors.white.withValues(alpha: .07)
                : cs.primary.withValues(alpha: .08),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: compacto
                  ? const EdgeInsets.symmetric(vertical: 8)
                  : const EdgeInsets.fromLTRB(8, 8, 12, 8),
              decoration: BoxDecoration(
                color: plana && seleccionado ? cs.primaryContainer : null,
                gradient: seleccionado && !plana
                    ? (sobreOscuro
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white.withValues(alpha: .20),
                                Colors.white.withValues(alpha: .08),
                              ],
                            )
                          : fondo)
                    : null,
                border: sobreOscuro && seleccionado
                    ? Border.all(color: Colors.white.withValues(alpha: .22))
                    : null,
                borderRadius: BorderRadius.circular(20),
                boxShadow: seleccionado && !sobreOscuro && !plana
                    ? [
                        BoxShadow(
                          color: cs.primary.withValues(
                            alpha: claro ? .32 : .28,
                          ),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ]
                    : null,
              ),
              child: contenido,
            ),
          ),
        ),
      ),
    );
  }
}
