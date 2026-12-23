import 'package:flutter/material.dart';
import '../../features/community/domain/modelos.dart';
import '../theme/ligaria_theme.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import '../utils/formato.dart';
import 'botones.dart';
import 'texto.dart';

/// Avatar circular con foto o monograma en tonos de la paleta.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    super.key,
    required this.nombre,
    this.fotoUrl,
    this.tam = 56,
    this.disponible = false,
    this.fondo,
    this.tinta,
  });
  final String nombre;
  final String? fotoUrl;

  /// Diámetro.
  final double tam;
  final bool disponible;

  /// Colores fijos del monograma; sin ellos dependen del nombre.
  final Color? fondo, tinta;

  static const _tonos = [
    (fondo: Paleta.verde, texto: Paleta.crema),
    (fondo: Paleta.verdeSecundario, texto: Paleta.crema),
    (fondo: Paleta.linea, texto: Paleta.verde),
  ];

  String get _iniciales {
    final p = nombre.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (p.isEmpty) return '?';
    return (p.first[0] + (p.length > 1 ? p[1][0] : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final base = _tonos[nombre.codeUnits.fold<int>(0, (a, b) => a + b) % _tonos.length];
    final tono = (fondo: fondo ?? base.fondo, texto: tinta ?? base.texto);
    final alto = tam;
    return Semantics(
      label: 'Foto de $nombre',
      image: true,
      child: SizedBox(
        width: tam,
        height: alto,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipOval(
              child: fotoUrl != null
                  ? Image.network(
                      fotoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _monograma(tono, tam),
                    )
                  : _monograma(tono, tam),
            ),
            if (disponible)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: Paleta.verdeSecundario,
                    border: Border.all(color: Paleta.blanco, width: 2),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _monograma(({Color fondo, Color texto}) t, double tam) => Container(
    color: t.fondo,
    alignment: Alignment.center,
    child: Text(_iniciales, style: Tipo.titulo(tam * .38, color: t.texto)),
  );
}

/// Acción de amistad según el estado: añadir, enviada (deshacer), aceptar/rechazar o ya amigos.
class FriendAction extends StatelessWidget {
  const FriendAction({
    super.key,
    required this.estado,
    required this.onAnadir,
    this.onCancelar,
    this.onAceptar,
    this.onRechazar,
    this.expandido = false,
  });
  final EstadoAmistad estado;
  final VoidCallback onAnadir;
  final VoidCallback? onCancelar, onAceptar, onRechazar;
  final bool expandido;

  @override
  Widget build(BuildContext context) {
    final w = switch (estado) {
      EstadoAmistad.ninguna => PrimaryButton(
        key: const ValueKey('anadir'),
        texto: 'Añadir',
        icono: Icons.person_add_alt_1_outlined,
        compacto: !expandido,
        expandido: expandido,
        onPressed: onAnadir,
      ),
      EstadoAmistad.enviada => SecondaryButton(
        key: const ValueKey('enviada'),
        texto: 'Enviada',
        icono: Icons.check,
        compacto: !expandido,
        expandido: expandido,
        onPressed: onCancelar,
      ),
      EstadoAmistad.amigo => Padding(
        key: const ValueKey('amigo'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check, size: 16, color: Paleta.verdeSecundario),
            const SizedBox(width: 6),
            Text('Amigos', style: Tipo.boton.copyWith(color: Paleta.verdeSecundario, fontSize: 13)),
          ],
        ),
      ),
      EstadoAmistad.recibida => Row(
        key: const ValueKey('recibida'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onRechazar != null)
            IconButton(
              tooltip: 'Rechazar',
              onPressed: onRechazar,
              icon: const Icon(Icons.close, size: 18, color: Paleta.grisTexto),
              style: IconButton.styleFrom(
                side: const BorderSide(color: Paleta.linea),
                minimumSize: const Size(36, 36),
                padding: EdgeInsets.zero,
              ),
            ),
          const SizedBox(width: 8),
          PrimaryButton(texto: 'Aceptar', compacto: true, onPressed: onAceptar),
        ],
      ),
    };
    return AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: w);
  }
}

/// Fila editorial de jugador: foto, nombre, deporte · nivel, localidad · distancia, acción final.
/// Se separa de la siguiente con un filete; no es una tarjeta.
class PlayerRow extends StatelessWidget {
  const PlayerRow({
    super.key,
    required this.jugador,
    this.onTap,
    this.trailing,
    this.subtitulo,
    this.compacta = false,
    this.mostrarDisponibilidad = false,
    this.sinFilete = false,
  });
  final Jugador jugador;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Sustituye a la línea «localidad · distancia» (p. ej. «Última actividad: ayer»).
  final String? subtitulo;
  final bool compacta, mostrarDisponibilidad, sinFilete;

  @override
  Widget build(BuildContext context) {
    final j = jugador;
    return Semantics(
      container: true,
      label: '${j.nombre}, ${Formato.deporte(j.deporte)}, nivel ${Formato.nivel(j.nivel)}',
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: EdgeInsets.only(bottom: sinFilete ? 0 : 10),
          padding: EdgeInsets.symmetric(vertical: compacta ? 10 : 14, horizontal: 14),
          decoration: BoxDecoration(
            color: sinFilete ? Colors.transparent : Paleta.blanco,
            borderRadius: BorderRadius.circular(radioEditorial + 2),
            boxShadow: sinFilete ? null : sombraTarjeta,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              PlayerAvatar(
                nombre: j.nombre,
                fotoUrl: j.fotoUrl,
                tam: compacta ? 44 : 56,
                disponible: j.disponibleHoy && mostrarDisponibilidad,
              ),
              SizedBox(width: compacta ? 14 : 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(j.nombre, style: Tipo.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Text(
                      '${Formato.deporte(j.deporte)} · Nivel ${Formato.nivel(j.nivel)}',
                      style: Tipo.cuerpoMedio.copyWith(fontSize: 13, color: Paleta.verdeSecundario),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitulo ?? '${j.localidad} · ${Formato.distancia(j.distanciaKm)}',
                      style: Tipo.secundario,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (mostrarDisponibilidad && j.disponibleHoy) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Disponible hoy',
                        style: Tipo.secundario.copyWith(color: Paleta.verdeSecundario, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Perfil destacado para listas horizontales: foto vertical y nombre debajo.
class PlayerTile extends StatelessWidget {
  const PlayerTile({super.key, required this.jugador, this.onTap, this.ancho = 128});
  final Jugador jugador;
  final VoidCallback? onTap;
  final double ancho;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(radioEditorial + 2),
    child: Container(
      width: ancho,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: Paleta.blanco,
        borderRadius: BorderRadius.circular(radioEditorial + 2),
        boxShadow: sombraTarjeta,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: PlayerAvatar(nombre: jugador.nombre, fotoUrl: jugador.fotoUrl, tam: ancho * .75)),
          const SizedBox(height: 10),
          Text(jugador.nombre, style: Tipo.nombre.copyWith(fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(
            '${Formato.deporte(jugador.deporte)} · ${Formato.nivel(jugador.nivel)}',
            style: Tipo.secundario.copyWith(fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

/// Cabecera del perfil: foto grande y bloque tipográfico. En pantallas anchas la foto va a la
/// izquierda; en móvil, encima, con el nombre en serif grande.
class PlayerProfileHeader extends StatelessWidget {
  const PlayerProfileHeader({super.key, required this.jugador, this.esYo = false});
  final Jugador jugador;
  final bool esYo;

  @override
  Widget build(BuildContext context) {
    final j = jugador;
    final texto = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(esYo ? 'Tu perfil' : 'Jugador${j.genero == Genero.mujer ? 'a' : ''}'),
        const SizedBox(height: 10),
        Text(j.nombre, style: Tipo.titulo(40)),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(Icons.place_outlined, size: 16, color: Paleta.grisTexto),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                esYo ? j.localidad : '${j.localidad} · a ${Formato.distancia(j.distanciaKm)}',
                style: Tipo.secundario.copyWith(fontSize: 14),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Etiqueta('${Formato.deporte(j.deporte)} principal', relleno: true),
            _Etiqueta('Nivel ${Formato.nivel(j.nivel)} · ${Formato.nivelNombre(j.nivel)}'),
            if (j.disponibleHoy && !esYo) const _Etiqueta('Disponible hoy', acento: true),
          ],
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.maxWidth >= 560;
        final foto = PlayerAvatar(
          nombre: j.nombre,
          fotoUrl: j.fotoUrl,
          tam: ancho ? 160 : 120,
        );
        return ancho
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [foto, const SizedBox(width: 32), Expanded(child: texto)],
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [foto, const SizedBox(height: 24), texto]);
      },
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto, {this.relleno = false, this.acento = false});
  final String texto;
  final bool relleno, acento;

  @override
  Widget build(BuildContext context) {
    final color = acento ? Paleta.terracota : (relleno ? Paleta.crema : Paleta.verde);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: relleno ? Paleta.verde : Colors.transparent,
        border: Border.all(color: acento ? Paleta.terracota : (relleno ? Paleta.verde : Paleta.linea)),
        borderRadius: BorderRadius.circular(radioEditorial),
      ),
      child: Text(texto, style: Tipo.boton.copyWith(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
    );
  }
}
