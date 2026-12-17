import 'package:flutter/material.dart';
import '../../core/idioma.dart';

/// Piezas comunes de los listados de la escuela (jugadores y equipos): mismo buscador, mismo
/// paginador y misma forma de comparar nombres.

/// Elementos por página en los listados.
const elementosPorPagina = 10;

/// Sin mayúsculas ni tildes, para que «maria» encuentre «María».
String textoPlano(String s) {
  const con = 'áàâäéèêëíìîïóòôöúùûüñç', sin = 'aaaaeeeeiiiioooouuuunc';
  return s.toLowerCase().split('').map((c) {
    final i = con.indexOf(c);
    return i < 0 ? c : sin[i];
  }).join();
}

/// Todas las palabras de [busqueda] deben aparecer en [nombre], en cualquier orden.
bool coincideNombre(String nombre, String busqueda) {
  final plano = textoPlano(nombre);
  return textoPlano(busqueda).split(' ').every(plano.contains);
}

/// Campo «Buscar por nombre» con botón para borrar.
class BuscadorLista extends StatelessWidget {
  const BuscadorLista({
    super.key,
    required this.controlador,
    required this.alCambiar,
    required this.alBorrar,
    this.claveCampo,
  });
  final TextEditingController controlador;
  final VoidCallback alCambiar;
  final VoidCallback alBorrar;
  final Key? claveCampo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: TextField(
      key: claveCampo,
      controller: controlador,
      onChanged: (_) => alCambiar(),
      textInputAction: TextInputAction.search,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      decoration: InputDecoration(
        hintText: context.l10n.buscarNombre,
        prefixIcon: const Icon(Icons.search),
        isDense: true,
        suffixIcon: controlador.text.isEmpty
            ? null
            : IconButton(
                key: const Key('borrar-busqueda'),
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: alBorrar,
              ),
      ),
    ),
  );
}

/// «‹ Página 1 de 3 ›».
class PaginadorLista extends StatelessWidget {
  const PaginadorLista({
    super.key,
    required this.pagina,
    required this.paginas,
    required this.alElegir,
  });
  final int pagina, paginas;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context) {
    final m = MaterialLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          key: const Key('pagina-anterior'),
          tooltip: m.previousPageTooltip,
          icon: const Icon(Icons.chevron_left),
          onPressed: pagina == 0 ? null : () => alElegir(pagina - 1),
        ),
        Text(context.l10n.paginaDe(pagina + 1, paginas)),
        IconButton(
          key: const Key('pagina-siguiente'),
          tooltip: m.nextPageTooltip,
          icon: const Icon(Icons.chevron_right),
          onPressed: pagina >= paginas - 1 ? null : () => alElegir(pagina + 1),
        ),
      ],
    );
  }
}
