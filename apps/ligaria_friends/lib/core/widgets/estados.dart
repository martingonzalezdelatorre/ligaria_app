import 'package:flutter/material.dart';
import '../l10n/textos.dart';
import '../theme/ligaria_theme.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import 'botones.dart';

/// Estado vacío: icono lineal enmarcado, título serif, texto y acción opcional.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.titulo,
    required this.texto,
    this.icono = Icons.people_outline,
    this.accion,
    this.onAccion,
    this.alineado = true,
  });
  final String titulo, texto;
  final IconData icono;
  final String? accion;
  final VoidCallback? onAccion;
  final bool alineado;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            border: Border.all(color: Paleta.linea),
            borderRadius: BorderRadius.circular(radioEditorial),
          ),
          child: Icon(icono, color: Paleta.verdeSecundario, size: 26),
        ),
        const SizedBox(height: 24),
        Text(titulo, style: Tipo.titulo(28)),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(texto, style: Tipo.cuerpo.copyWith(color: Paleta.grisTexto)),
        ),
        if (accion != null && onAccion != null) ...[
          const SizedBox(height: 24),
          PrimaryButton(texto: accion!, onPressed: onAccion),
        ],
      ],
    ),
  );
}

/// Estado de error con reintento.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.onReintentar, this.titulo = T.errorTitulo, this.texto = T.errorTexto});
  final VoidCallback onReintentar;
  final String titulo, texto;

  @override
  Widget build(BuildContext context) => EmptyState(
    titulo: titulo,
    texto: texto,
    icono: Icons.cloud_off_outlined,
    accion: T.reintentar,
    onAccion: onReintentar,
  );
}

/// Esqueleto de carga: filas con bloques crema-oscuro y pulso suave.
class LoadingRows extends StatefulWidget {
  const LoadingRows({super.key, this.filas = 5});
  final int filas;
  @override
  State<LoadingRows> createState() => _LoadingRowsState();
}

class _LoadingRowsState extends State<LoadingRows> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bloque(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: Paleta.linea, borderRadius: BorderRadius.circular(radioEditorial)),
    );
    return Semantics(
      label: T.cargando,
      child: FadeTransition(
        opacity: Tween(begin: .45, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Column(
          children: [
            for (var i = 0; i < widget.filas; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.linea))),
                child: Row(
                  children: [
                    bloque(56, 56),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [bloque(160, 14), const SizedBox(height: 10), bloque(110, 11)],
                      ),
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
