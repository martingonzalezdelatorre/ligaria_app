import 'package:flutter/material.dart';
import '../l10n/textos.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import '../utils/responsive.dart';
import 'botones.dart';
import 'entradas.dart';
import 'texto.dart';

/// Panel de filtros: título serif, contenido desplazable y pie con «Limpiar» + «Aplicar».
/// Se usa dentro de [mostrarHojaFiltros] y también inline en escritorio ([sinCabecera]).
class FilterBottomSheet extends StatelessWidget {
  const FilterBottomSheet({
    super.key,
    required this.titulo,
    required this.child,
    required this.onAplicar,
    required this.onLimpiar,
    this.textoAplicar = T.aplicar,
  });
  final String titulo, textoAplicar;
  final Widget child;
  final VoidCallback onAplicar, onLimpiar;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 12, 8),
          child: Row(
            children: [
              Expanded(child: Text(titulo, style: Tipo.titulo(30))),
              IconButton(
                tooltip: 'Cerrar',
                icon: const Icon(Icons.close, size: 22),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        const Divider(),
        Flexible(
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 16), child: child),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Row(
            children: [
              InlineAction(texto: T.limpiar, onTap: onLimpiar),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PrimaryButton(texto: textoAplicar, onPressed: onAplicar),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Abre un panel inferior en móvil o un diálogo centrado en tablet y ordenador.
Future<R?> mostrarHojaFiltros<R>(BuildContext context, {required WidgetBuilder builder}) {
  final velo = Paleta.verde.withValues(alpha: .35);
  if (Bp.esTablet(context)) {
    return showDialog<R>(
      context: context,
      barrierColor: velo,
      builder: (_) => Dialog(
        constraints: const BoxConstraints(maxWidth: 560),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Builder(builder: builder),
      ),
    );
  }
  return showModalBottomSheet<R>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: velo,
    builder: builder,
  );
}

/// Grupo de opciones con título (sobretítulo) y chips de selección.
class OptionGroup<V> extends StatelessWidget {
  const OptionGroup({
    super.key,
    required this.titulo,
    required this.opciones,
    required this.seleccionadas,
    required this.onToggle,
  });
  final String titulo;

  /// Valor → etiqueta.
  final Map<V, String> opciones;
  final Set<V> seleccionadas;
  final ValueChanged<V> onToggle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(titulo),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in opciones.entries)
              LgFilterChip(
                texto: e.value,
                seleccionado: seleccionadas.contains(e.key),
                onTap: () => onToggle(e.key),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Deslizador con título y valor actual a la derecha.
class SliderGroup extends StatelessWidget {
  const SliderGroup({super.key, required this.titulo, required this.valorTexto, required this.slider});
  final String titulo, valorTexto;
  final Widget slider;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Eyebrow(titulo)),
            Text(valorTexto, style: Tipo.cuerpoMedio.copyWith(fontSize: 14)),
          ],
        ),
        slider,
      ],
    ),
  );
}
