import 'package:flutter/material.dart';
import '../theme/ligaria_theme.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';

/// Acción principal. Verde oscuro por defecto; con [acento] usa el terracota (solo para la
/// acción más importante de una pantalla, p. ej. «Unirme al partido»).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
    this.acento = false,
    this.cargando = false,
    this.expandido = false,
    this.compacto = false,
  });
  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final bool acento, cargando, expandido, compacto;

  @override
  Widget build(BuildContext context) {
    final boton = FilledButton(
      onPressed: cargando ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: acento ? Paleta.terracota : Paleta.verde,
        foregroundColor: acento ? Paleta.blanco : Paleta.crema,
        disabledBackgroundColor: cargando ? (acento ? Paleta.terracota : Paleta.verde) : Paleta.linea,
        disabledForegroundColor: cargando ? Paleta.crema : Paleta.grisTexto,
        minimumSize: Size(compacto ? 0 : 64, compacto ? 36 : 48),
        padding: EdgeInsets.symmetric(horizontal: compacto ? 14 : 24),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: cargando
            ? const SizedBox(
                key: ValueKey('cargando'),
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Paleta.crema),
              )
            : Row(
                key: const ValueKey('texto'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icono != null) ...[Icon(icono, size: 18), const SizedBox(width: 8)],
                  Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
    return expandido ? SizedBox(width: double.infinity, child: boton) : boton;
  }
}

/// Acción secundaria: contorno fino, sin relleno.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
    this.expandido = false,
    this.compacto = false,
  });
  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final bool expandido, compacto;

  @override
  Widget build(BuildContext context) {
    final boton = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: Size(compacto ? 0 : 64, compacto ? 36 : 48),
        padding: EdgeInsets.symmetric(horizontal: compacto ? 14 : 24),
        side: BorderSide(color: onPressed == null ? Paleta.linea : Paleta.verde),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[Icon(icono, size: 18), const SizedBox(width: 8)],
          Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
    return expandido ? SizedBox(width: double.infinity, child: boton) : boton;
  }
}

/// Enlace de texto subrayado, para acciones discretas («Ver todos», «Rechazar»).
class InlineAction extends StatelessWidget {
  const InlineAction({super.key, required this.texto, required this.onTap, this.color = Paleta.verde});
  final String texto;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(radioEditorial),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Text(
        texto,
        style: Tipo.boton.copyWith(
          fontSize: 13,
          color: color,
          decoration: TextDecoration.underline,
          decorationColor: color,
          decorationThickness: 1,
        ),
      ),
    ),
  );
}
