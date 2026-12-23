import 'package:flutter/material.dart';
import '../l10n/textos.dart';
import '../theme/paleta.dart';
import 'ancho.dart';

/// Barra inferior del móvil: los apartados del menú de la web, en el mismo orden, con «Crear»
/// en el centro.
class BottomNavigation extends StatelessWidget {
  const BottomNavigation({super.key, required this.indice, required this.onChanged, required this.onCrear});

  /// Pestaña abierta; el perfil (4) no está en la barra y no marca ninguna.
  final int indice;
  final ValueChanged<int> onChanged;
  final VoidCallback? onCrear;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Paleta.blanco,
      border: Border(top: BorderSide(color: Ancho.linea)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            _destino(0, T.navInicio, Icons.home_outlined),
            _destino(2, T.navPartidos, Icons.sports_tennis_outlined),
            Expanded(
              child: Semantics(
                button: true,
                label: T.crearPartido,
                excludeSemantics: true,
                onTap: onCrear,
                child: InkWell(
                  onTap: onCrear,
                  child: _columna(
                    const Icon(Icons.add, size: 22, color: Ancho.sobreNaranja),
                    'Crear',
                    fondo: Paleta.terracota,
                    color: Ancho.tinta,
                  ),
                ),
              ),
            ),
            _destino(1, T.navDescubrir, Icons.search),
            _destino(3, T.navAmigos, Icons.people_outline),
          ],
        ),
      ),
    ),
  );

  Widget _destino(int i, String texto, IconData icono) {
    final activo = i == indice;
    return Expanded(
      child: Semantics(
        button: true,
        selected: activo,
        label: texto,
        excludeSemantics: true,
        onTap: () => onChanged(i),
        child: InkWell(
          onTap: () => onChanged(i),
          child: _columna(
            Icon(icono, size: 22, color: activo ? Colors.white : Ancho.gris),
            texto,
            fondo: activo ? Paleta.verde : Paleta.verde.withValues(alpha: 0),
            color: activo ? Paleta.verde : Ancho.gris,
            negrita: activo,
          ),
        ),
      ),
    );
  }

  static Widget _columna(Widget icono, String texto, {required Color fondo, required Color color, bool negrita = false}) =>
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: 50,
            height: 30,
            decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(15)),
            child: icono,
          ),
          const SizedBox(height: 4),
          Text(
            texto,
            maxLines: 1,
            style: Ancho.texto(11, peso: negrita ? FontWeight.w700 : FontWeight.w500, color: color, alto: 1.2),
          ),
        ],
      );
}
