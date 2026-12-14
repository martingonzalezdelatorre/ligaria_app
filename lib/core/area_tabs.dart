import 'package:flutter/material.dart';
import 'theme.dart';

/// Una sección de un área (icono + etiqueta + contenido).
class SeccionArea {
  const SeccionArea(
    this.icono,
    this.etiqueta,
    this.contenido, {
    this.iconoActivo,
    this.etiquetaCorta,
  });
  final IconData icono;
  final IconData? iconoActivo;
  final String etiqueta;

  /// Etiqueta abreviada para la barra inferior del móvil (opcional).
  final String? etiquetaCorta;
  final Widget contenido;
}

/// Navegación de secciones adaptable: barra inferior en móvil y pestañas subrayadas arriba en pantallas anchas.
class AreaTabs extends StatefulWidget {
  const AreaTabs({super.key, required this.secciones});
  final List<SeccionArea> secciones;
  @override
  State<AreaTabs> createState() => _AreaTabsState();
}

class _AreaTabsState extends State<AreaTabs> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.secciones;
    final ancha = MediaQuery.sizeOf(context).width >= Pantalla.compacta + 120;
    final cuerpo = KeyedSubtree(key: ValueKey(_i), child: s[_i].contenido);
    if (ancha) {
      return Column(
        children: [
          _Subrayadas(
            secciones: s,
            indice: _i,
            onSelect: (i) => setState(() => _i = i),
          ),
          Expanded(child: cuerpo),
        ],
      );
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: cuerpo,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Marca.de(context).borde)),
        ),
        child: NavigationBar(
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: _i,
          onDestinationSelected: (i) => setState(() => _i = i),
          destinations: [
            for (final x in s)
              NavigationDestination(
                icon: Icon(x.icono),
                selectedIcon: Icon(x.iconoActivo ?? x.icono),
                label: x.etiquetaCorta ?? x.etiqueta,
              ),
          ],
        ),
      ),
    );
  }
}

class _Subrayadas extends StatelessWidget {
  const _Subrayadas({
    required this.secciones,
    required this.indice,
    required this.onSelect,
  });
  final List<SeccionArea> secciones;
  final int indice;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Marca.de(context).borde)),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < secciones.length; i++)
                InkWell(
                  onTap: () => onSelect(i),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: i == indice ? cs.primary : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          secciones[i].icono,
                          size: 18,
                          color: i == indice ? cs.primary : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          secciones[i].etiqueta,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: i == indice
                                    ? cs.primary
                                    : cs.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
