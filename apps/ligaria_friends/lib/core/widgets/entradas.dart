import 'package:flutter/material.dart';
import '../../features/community/domain/modelos.dart';
import '../theme/ligaria_theme.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import '../utils/formato.dart';
import '../l10n/textos.dart';

/// Campo de búsqueda destacado. Con [soloLectura] actúa como atajo que lleva a otra pantalla.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onTap,
    this.soloLectura = false,
    this.autofocus = false,
  });
  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool soloLectura, autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    onTap: onTap,
    readOnly: soloLectura,
    autofocus: autofocus,
    textInputAction: TextInputAction.search,
    style: Tipo.cuerpo,
    cursorColor: Paleta.verde,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search, color: Paleta.verde, size: 22),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      suffixIcon: !soloLectura && controller != null
          ? ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller!,
              builder: (_, v, _) => v.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: 'Borrar',
                      icon: const Icon(Icons.close, size: 18, color: Paleta.grisTexto),
                      onPressed: () {
                        controller!.clear();
                        onChanged?.call('');
                      },
                    ),
            )
          : null,
    ),
  );
}

/// Chip de filtro: contorno fino; seleccionado, relleno verde. Puede mostrar un icono final
/// (desplegable) o una cruz para quitarlo.
class LgFilterChip extends StatelessWidget {
  const LgFilterChip({
    super.key,
    required this.texto,
    required this.onTap,
    this.seleccionado = false,
    this.desplegable = false,
    this.icono,
  });
  final String texto;
  final VoidCallback onTap;
  final bool seleccionado, desplegable;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    final fg = seleccionado ? Paleta.crema : Paleta.verde;
    return Semantics(
      button: true,
      selected: seleccionado,
      label: texto,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: seleccionado ? Paleta.verde : Paleta.blanco,
          border: Border.all(color: seleccionado ? Paleta.verde : Paleta.linea),
          borderRadius: BorderRadius.circular(999),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icono != null) ...[Icon(icono, size: 16, color: fg), const SizedBox(width: 6)],
                Text(texto, style: Tipo.boton.copyWith(fontSize: 13, color: fg, fontWeight: FontWeight.w500)),
                if (desplegable) ...[const SizedBox(width: 4), Icon(Icons.keyboard_arrow_down, size: 16, color: fg)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fila horizontal desplazable de chips.
class FilterChipRow extends StatelessWidget {
  const FilterChipRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 8), children[i]],
      ],
    ),
  );
}

/// Selector de deporte editorial (Tenis | Pádel) con subrayado. [valor] nulo = «Todos» cuando
/// [permitirTodos] está activo.
class SportSelector extends StatelessWidget {
  const SportSelector({
    super.key,
    required this.valor,
    required this.onChanged,
    this.permitirTodos = false,
  });
  final Disciplina? valor;
  final ValueChanged<Disciplina?> onChanged;
  final bool permitirTodos;

  @override
  Widget build(BuildContext context) {
    Widget opcion(String t, Disciplina? d) {
      final sel = valor == d;
      return Semantics(
        button: true,
        selected: sel,
        child: InkWell(
          onTap: () => onChanged(d),
          child: Container(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
            margin: const EdgeInsets.only(right: 24),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: sel ? Paleta.verde : Colors.transparent, width: 2)),
            ),
            child: Text(
              t,
              style: Tipo.titulo(22, color: sel ? Paleta.verde : Paleta.grisTexto),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        if (permitirTodos) opcion('Todos', null),
        opcion(T.tenis, Disciplina.tenis),
        opcion(T.padel, Disciplina.padel),
        opcion(T.pickleball, Disciplina.pickleball),
      ],
    );
  }
}

/// Bloque grande de elección de deporte (asistente de creación).
class SportChoiceTile extends StatelessWidget {
  const SportChoiceTile({super.key, required this.deporte, required this.seleccionado, required this.onTap});
  final Disciplina deporte;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = seleccionado ? Paleta.crema : Paleta.verde;
    return Semantics(
      button: true,
      selected: seleccionado,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: seleccionado ? Paleta.verde : Paleta.blanco,
          border: Border.all(color: seleccionado ? Paleta.verde : Paleta.linea),
          borderRadius: BorderRadius.circular(radioEditorial),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deporte == Disciplina.tenis ? '1 vs 1 · dobles' : '2 vs 2',
                        style: Tipo.sobretitulo.copyWith(color: seleccionado ? Paleta.linea : Paleta.grisTexto),
                      ),
                      const SizedBox(height: 10),
                      Text(Formato.deporte(deporte), style: Tipo.titulo(36, color: fg)),
                    ],
                  ),
                ),
                Icon(seleccionado ? Icons.check : Icons.arrow_forward, color: fg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pestañas editoriales: texto con subrayado fino. Admite un contador (terracota si [destacar]).
class EditorialTabs extends StatelessWidget {
  const EditorialTabs({
    super.key,
    required this.etiquetas,
    required this.indice,
    required this.onChanged,
    this.contadores,
    this.destacar = const {},
    this.tam = 14,
  });
  final List<String> etiquetas;
  final int indice;
  final ValueChanged<int> onChanged;
  final Map<int, int>? contadores;

  /// Índices cuyo contador se resalta en terracota (p. ej. solicitudes pendientes).
  final Set<int> destacar;
  final double tam;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Paleta.linea))),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < etiquetas.length; i++)
            Semantics(
              button: true,
              selected: i == indice,
              child: InkWell(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(right: 28),
                  padding: const EdgeInsets.only(top: 12, bottom: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: i == indice ? Paleta.verde : Colors.transparent, width: 2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        etiquetas[i],
                        style: Tipo.boton.copyWith(
                          fontSize: tam,
                          fontWeight: i == indice ? FontWeight.w600 : FontWeight.w500,
                          color: i == indice ? Paleta.verde : Paleta.grisTexto,
                        ),
                      ),
                      if ((contadores?[i] ?? 0) > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${contadores![i]}',
                          style: Tipo.boton.copyWith(
                            fontSize: 12,
                            color: destacar.contains(i) ? Paleta.terracota : Paleta.grisTexto,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
