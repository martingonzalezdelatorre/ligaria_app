import 'package:flutter/material.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import 'botones.dart';

/// Sobretítulo en versalitas.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.texto, {super.key, this.color});
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: Tipo.sobretitulo.copyWith(color: color, fontSize: 13, letterSpacing: 0, fontWeight: FontWeight.w600),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}

/// Título serif de gran tamaño. [enfasis] (parte final del texto) se compone en cursiva y verde
/// secundario, un detalle típico de la tipografía editorial.
class EditorialTitle extends StatelessWidget {
  const EditorialTitle(
    this.texto, {
    super.key,
    this.enfasis,
    this.sobretitulo,
    this.subtitulo,
    this.tam = 44,
    this.sangriaSubtitulo = 0,
  });
  final String texto;
  final String? enfasis;
  final String? sobretitulo;
  final String? subtitulo;
  final double tam;

  /// Sangría izquierda del subtítulo: da la composición asimétrica.
  final double sangriaSubtitulo;

  @override
  Widget build(BuildContext context) {
    // Estilo app: título de pantalla compacto, sin sobretítulo ni énfasis tipográfico.
    final base = Tipo.titulo(30).copyWith(fontSize: tam >= 40 ? 30 : 26);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(texto, style: base),
        ),
        if (subtitulo != null) ...[
          const SizedBox(height: 6),
          Text(subtitulo!, style: Tipo.cuerpo.copyWith(color: Paleta.grisTexto, fontSize: 15)),
        ],
      ],
    );
  }
}

/// Cabecera de sección: versalitas, filete fino y acción opcional a la derecha.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.titulo, {super.key, this.accion, this.onAccion, this.padding = const EdgeInsets.only(top: 40)});
  final String titulo;
  final String? accion;
  final VoidCallback? onAccion;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(titulo, style: Tipo.titulo(22).copyWith(fontSize: 19)),
              ),
            ),
            if (accion != null && onAccion != null) InlineAction(texto: accion!, onTap: onAccion!),
          ],
        ),
        const SizedBox(height: 10),
      ],
    ),
  );
}
