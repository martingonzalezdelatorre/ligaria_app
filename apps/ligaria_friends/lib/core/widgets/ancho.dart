import 'package:flutter/material.dart';
import '../../features/community/domain/modelos.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import '../utils/formato.dart';
import '../utils/responsive.dart';
import 'jugador_widgets.dart';
import 'pistas.dart';

/// Medidas, colores y texto de las pantallas principales, comunes a móvil, tablet y ordenador.
abstract final class Ancho {
  static const tinta = Color(0xFF12201B);
  static const gris = Color(0xFF56625C);
  static const linea = Color(0xFFDCE3DF);
  static const borde = Color(0xFFC3CDC8);
  static const suave = Color(0xFFF3F6F4);
  static const neutro = Color(0xFFE6EEEA);
  static const verdeOscuro = Color(0xFF0A4431);
  static const azul = Color(0xFF2F6CA3);
  static const tierra = Color(0xFFB5461F);

  /// Texto sobre el naranja de la marca (el blanco no llega al contraste mínimo).
  static const sobreNaranja = Color(0xFF23100A);

  static const contenidoMax = 1280.0;

  /// Tamaño de teléfono: menos aire entre bloques y filtros en una fila que se desliza.
  static bool estrecho(BuildContext c) => !Bp.esTablet(c);

  static TextStyle texto(double tam, {FontWeight peso = FontWeight.w400, Color color = tinta, double alto = 1.45}) =>
      TextStyle(
        fontFamily: Tipo.sans,
        fontSize: tam,
        height: alto,
        fontWeight: peso,
        color: color,
        letterSpacing: tam >= 19 ? -tam * .02 : 0,
      );

  static TextStyle titulo(double tam, {Color color = tinta}) =>
      texto(tam, peso: FontWeight.w700, color: color, alto: 1.12);
}

/// Página de escritorio: desplazable, centrada, con el contenido a [Ancho.contenidoMax] como
/// mucho y la misma separación entre bloques.
class PaginaAncha extends StatelessWidget {
  const PaginaAncha({super.key, required this.children, this.separacion = 56});
  final List<Widget> children;
  final double separacion;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final margen = (c.maxWidth * .05).clamp(20.0, 56.0);
      final estrecho = Ancho.estrecho(context);
      final hueco = estrecho ? separacion * .7 : separacion;
      return SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: Ancho.contenidoMax + margen * 2),
            child: Padding(
              padding: EdgeInsets.fromLTRB(margen, estrecho ? 24 : 44, margen, estrecho ? 40 : 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: hueco), children[i]],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Título de la pantalla, una línea de contexto y, a la derecha, el buscador u otra acción.
class CabeceraAncha extends StatelessWidget {
  const CabeceraAncha({super.key, required this.titulo, required this.detalle, this.lado});
  final String titulo, detalle;
  final Widget? lado;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final textos = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(titulo, style: Ancho.titulo(c.maxWidth < 700 ? 26 : 32))),
          SizedBox(height: Ancho.estrecho(context) ? 6 : 10),
          Text(detalle, style: Ancho.texto(15, color: Ancho.gris)),
        ],
      );
      if (lado == null) return textos;
      return c.maxWidth < 700
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [textos, const SizedBox(height: 20), lado!],
            )
          : Row(
              children: [
                Expanded(child: textos),
                const SizedBox(width: 40),
                SizedBox(width: 380, child: lado),
              ],
            );
    },
  );
}

/// Bloque con título de sección y enlace opcional a la derecha.
class SeccionAncha extends StatelessWidget {
  const SeccionAncha({super.key, required this.titulo, required this.child, this.enlace, this.onEnlace});
  final String titulo;
  final String? enlace;
  final VoidCallback? onEnlace;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(titulo, style: Ancho.titulo(20)))),
          if (enlace != null) EnlaceAncho(enlace!, onTap: onEnlace),
        ],
      ),
      SizedBox(height: Ancho.estrecho(context) ? 14 : 24),
      child,
    ],
  );
}

/// Filtros, días o pestañas: en móvil, una fila que se desliza hasta el borde de la pantalla; en
/// el resto, tantas líneas como hagan falta.
class FilaDeslizable extends StatelessWidget {
  const FilaDeslizable({super.key, required this.children, this.hueco = 10});
  final List<Widget> children;
  final double hueco;

  @override
  Widget build(BuildContext context) => Ancho.estrecho(context)
      ? SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(spacing: hueco, children: children),
        )
      : Wrap(
          spacing: hueco,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: children,
        );
}

class EnlaceAncho extends StatelessWidget {
  const EnlaceAncho(this.texto, {super.key, required this.onTap, this.icono});
  final String texto;
  final VoidCallback? onTap;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    final estilo = TextButton.styleFrom(
      foregroundColor: Paleta.verde,
      textStyle: Ancho.texto(15, peso: FontWeight.w600, alto: 1.2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      shape: const StadiumBorder(),
    );
    return icono == null
        ? TextButton(onPressed: onTap, style: estilo, child: Text(texto))
        : TextButton.icon(onPressed: onTap, style: estilo, icon: Icon(icono, size: 20), label: Text(texto));
  }
}

/// Rejilla que mete tantas columnas como quepan con [minimo] de ancho cada una.
class RejillaAncha extends StatelessWidget {
  const RejillaAncha({
    super.key,
    required this.minimo,
    required this.children,
    this.huecoX = 28,
    this.huecoY = 40,
    this.ajustar = false,
    this.igualar = false,
    this.sinSobrantes = false,
  });
  final double minimo, huecoX, huecoY;
  final List<Widget> children;

  /// Con pocos elementos, los ensancha hasta ocupar toda la fila.
  final bool ajustar;

  /// Misma altura en cada fila (los hijos no pueden usar `LayoutBuilder`).
  final bool igualar;

  /// Recorta la última fila si queda a medias (para avances con «Ver todos»).
  final bool sinSobrantes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      var cols = ((c.maxWidth + huecoX) / (minimo + huecoX)).floor().clamp(1, 12);
      if (ajustar && children.length < cols && children.isNotEmpty) cols = children.length;
      final n = sinSobrantes && children.length >= cols ? children.length - children.length % cols : children.length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < n; i += cols) ...[
            if (i > 0) SizedBox(height: huecoY),
            _fila([for (var k = i; k < i + cols; k++) k < n ? children[k] : const SizedBox.shrink()]),
          ],
        ],
      );
    },
  );

  Widget _fila(List<Widget> hijos) {
    final fila = Row(
      crossAxisAlignment: igualar ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < hijos.length; i++) ...[if (i > 0) SizedBox(width: huecoX), Expanded(child: hijos[i])],
      ],
    );
    return igualar ? IntrinsicHeight(child: fila) : fila;
  }
}

enum TonoBoton { verde, contorno, naranja }

/// Botón de píldora. El naranja queda para «Crear partido» y «Unirme».
class BotonAncho extends StatelessWidget {
  const BotonAncho(
    this.texto, {
    super.key,
    required this.onPressed,
    this.tono = TonoBoton.verde,
    this.icono,
    this.compacto = false,
    this.expandido = false,
    this.cargando = false,
  });
  final String texto;
  final VoidCallback? onPressed;
  final TonoBoton tono;
  final IconData? icono;
  final bool compacto, expandido, cargando;

  @override
  Widget build(BuildContext context) {
    final (fondo, letra) = switch (tono) {
      TonoBoton.verde => (Paleta.verde, Colors.white),
      TonoBoton.contorno => (Colors.white, Paleta.verde),
      TonoBoton.naranja => (Paleta.terracota, Ancho.sobreNaranja),
    };
    final boton = FilledButton(
      onPressed: cargando ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: fondo,
        foregroundColor: letra,
        disabledBackgroundColor: cargando ? fondo : Ancho.neutro,
        disabledForegroundColor: cargando ? letra : Ancho.gris,
        minimumSize: Size(0, tono == TonoBoton.naranja ? 46 : (compacto ? 38 : 42)),
        padding: EdgeInsets.symmetric(horizontal: compacto ? 16 : 24),
        shape: const StadiumBorder(),
        side: tono == TonoBoton.contorno && onPressed != null ? const BorderSide(color: Paleta.verde, width: 1.5) : null,
        textStyle: Ancho.texto(14, peso: tono == TonoBoton.naranja ? FontWeight.w700 : FontWeight.w600, alto: 1.2),
      ),
      child: cargando
          ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: letra))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icono != null) ...[Icon(icono, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
    );
    return expandido ? SizedBox(width: double.infinity, child: boton) : boton;
  }
}

/// Buscador redondeado sobre fondo suave.
class BuscadorAncho extends StatelessWidget {
  const BuscadorAncho({super.key, required this.pista, this.controller, this.onChanged, this.onTap});
  final String pista;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  /// Si se indica, el campo solo sirve de atajo a otra pantalla.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder borde(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: c, width: 2));
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onTap: onTap,
      readOnly: onTap != null,
      textInputAction: TextInputAction.search,
      style: Ancho.texto(15),
      decoration: InputDecoration(
        hintText: pista,
        hintStyle: Ancho.texto(15, color: Ancho.gris),
        filled: true,
        fillColor: Ancho.suave,
        hoverColor: Ancho.neutro,
        contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 20),
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 18, right: 10),
          child: Icon(Icons.search, size: 22, color: Ancho.gris),
        ),
        enabledBorder: borde(Colors.transparent),
        focusedBorder: borde(onTap == null ? Paleta.verde : Colors.transparent),
      ),
    );
  }
}

/// Filtro desplegable con forma de píldora. Se rellena cuando la opción no es la primera
/// («Todos», «Cualquiera»…).
class FiltroAncho<V> extends StatelessWidget {
  const FiltroAncho({
    super.key,
    required this.nombre,
    required this.opciones,
    required this.valor,
    required this.onChanged,
    this.texto,
  });

  /// Para lectores de pantalla y como ayuda al pasar el ratón.
  final String nombre;
  final Map<V, String> opciones;
  final V valor;
  final ValueChanged<V> onChanged;

  /// Texto cuando el valor no coincide con ninguna opción.
  final String? texto;

  @override
  Widget build(BuildContext context) {
    final claves = opciones.keys.toList();
    final actual = claves.indexOf(valor);
    return PopupMenuButton<int>(
      tooltip: nombre,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      borderRadius: BorderRadius.circular(24),
      onSelected: (i) => onChanged(claves[i]),
      itemBuilder: (_) => [
        for (var i = 0; i < claves.length; i++)
          PopupMenuItem(
            value: i,
            height: 46,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    opciones[claves[i]]!,
                    style: Ancho.texto(14, peso: i == actual ? FontWeight.w600 : FontWeight.w400),
                  ),
                ),
                const SizedBox(width: 16),
                Icon(Icons.check, size: 20, color: i == actual ? Paleta.verde : Colors.transparent),
              ],
            ),
          ),
      ],
      child: PildoraAncha(
        texto: actual >= 0 ? opciones[valor]! : (texto ?? nombre),
        activa: actual != 0,
        icono: Icons.keyboard_arrow_down,
      ),
    );
  }
}

/// Aspecto de los filtros; con [onTap] funciona como botón suelto.
class PildoraAncha extends StatelessWidget {
  const PildoraAncha({super.key, required this.texto, this.activa = false, this.icono, this.onTap});
  final String texto;
  final bool activa;
  final IconData? icono;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = activa ? Paleta.verde : Ancho.tinta;
    final contenido = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: activa ? Ancho.neutro : null,
        border: Border.all(color: activa ? Paleta.verde : Ancho.borde),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Ancho.texto(14, peso: activa ? FontWeight.w600 : FontWeight.w500, color: color, alto: 1.2),
            ),
          ),
          if (icono != null) ...[const SizedBox(width: 8), Icon(icono, size: 20, color: color)],
        ],
      ),
    );
    return onTap == null
        ? contenido
        : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(24), child: contenido);
  }
}

/// Pestañas de texto con subrayado.
class PestanasAnchas extends StatelessWidget {
  const PestanasAnchas({super.key, required this.textos, required this.indice, required this.onChanged});
  final List<String> textos;
  final int indice;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Ancho.linea))),
    child: FilaDeslizable(
      hueco: Ancho.estrecho(context) ? 24 : 32,
      children: [
        for (var i = 0; i < textos.length; i++)
          Semantics(
            button: true,
            selected: i == indice,
            child: InkWell(
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: i == indice ? Paleta.verde : Colors.transparent, width: 3)),
                ),
                child: Text(
                  textos[i],
                  style: Ancho.texto(
                    15,
                    peso: i == indice ? FontWeight.w600 : FontWeight.w500,
                    color: i == indice ? Ancho.tinta : Ancho.gris,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Bloque de fondo suave para llamadas a la acción.
class BandaAncha extends StatelessWidget {
  const BandaAncha({super.key, required this.titulo, required this.texto, required this.accion});
  final String titulo, texto;
  final Widget accion;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(Ancho.estrecho(context) ? 24 : 36),
    decoration: BoxDecoration(color: Ancho.suave, borderRadius: BorderRadius.circular(28)),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 32,
      runSpacing: 20,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: Ancho.titulo(19)),
            const SizedBox(height: 8),
            Text(texto, style: Ancho.texto(15, color: Ancho.gris)),
          ],
        ),
        accion,
      ],
    ),
  );
}

/// Tarjeta de partido: la pista, la fecha encima y quién va.
class TarjetaPartido extends StatelessWidget {
  const TarjetaPartido({super.key, required this.partido, required this.jugadores, required this.onTap, this.inscrito = false});
  final Partido partido;
  final List<Jugador> jugadores;
  final VoidCallback onTap;
  final bool inscrito;

  @override
  Widget build(BuildContext context) {
    final p = partido;
    final estado = p.cancelado ? 'Cancelado' : (inscrito ? 'Estás apuntado' : Formato.plazas(p.libres));
    return Semantics(
      button: true,
      label: '${p.titulo}, ${Formato.cuando(p.inicio)}, ${p.club}, ${Formato.nivelDe(p)}, $estado',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Opacity(
                  opacity: p.cancelado ? .45 : 1,
                  child: ClipRRect(borderRadius: BorderRadius.circular(22), child: PistaEscena.de(p)),
                ),
                Positioned(left: 14, top: 14, child: _Fecha(p)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          p.titulo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Ancho.texto(17, peso: FontWeight.w700, alto: 1.3).copyWith(
                            decoration: p.cancelado ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        p.precio == null ? 'Gratis' : Formato.precio(p.precio!),
                        style: Ancho.texto(17, peso: FontWeight.w700, alto: 1.3),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${Formato.hora(p.inicio)}, ${p.club}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ancho.texto(14, color: Ancho.gris),
                  ),
                  Text(Formato.nivelDe(p), style: Ancho.texto(14, color: Ancho.gris)),
                  const SizedBox(height: 16),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final j in jugadores) AvatarAncho(j, tam: 38),
                      if (!p.cancelado)
                        for (var i = 0; i < p.libres; i++) const HuecoLibre(),
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          estado,
                          style: Ancho.texto(14, peso: FontWeight.w600, color: p.cancelado ? Ancho.tierra : Ancho.tinta),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fecha extends StatelessWidget {
  const _Fecha(this.partido);
  final Partido partido;

  @override
  Widget build(BuildContext context) {
    final color = colorPista(partido.deporte);
    return Container(
      constraints: const BoxConstraints(minWidth: 58),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Text(Formato.diaBreve(partido.inicio), style: Ancho.texto(13, peso: FontWeight.w600, color: color, alto: 1.3)),
          Text('${partido.inicio.day}', style: Ancho.texto(20, peso: FontWeight.w700, color: color, alto: 1.05)),
        ],
      ),
    );
  }
}

/// Avatar de tono neutro: en escritorio el color queda para las pistas y las acciones.
class AvatarAncho extends StatelessWidget {
  const AvatarAncho(this.jugador, {super.key, this.tam = 60, this.disponible = false});
  final Jugador jugador;
  final double tam;
  final bool disponible;

  @override
  Widget build(BuildContext context) => PlayerAvatar(
    nombre: jugador.nombre,
    fotoUrl: jugador.fotoUrl,
    tam: tam,
    disponible: disponible,
    fondo: Ancho.neutro,
    tinta: Paleta.verde,
  );
}
