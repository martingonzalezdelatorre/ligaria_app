import 'package:flutter/material.dart';
import '../l10n/textos.dart';
import '../theme/ligaria_theme.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';

class DestinoNav {
  const DestinoNav(this.texto, this.icono, this.activo);
  final String texto;
  final IconData icono, activo;
}

const destinosNav = [
  DestinoNav(T.navInicio, Icons.home_outlined, Icons.home_rounded),
  DestinoNav(T.navDescubrir, Icons.explore_outlined, Icons.explore),
  DestinoNav(T.navPartidos, Icons.sports_tennis_outlined, Icons.sports_tennis),
  DestinoNav(T.navAmigos, Icons.people_outline, Icons.people_alt),
  DestinoNav(T.navPerfil, Icons.person_outline, Icons.person),
];

/// Barra de navegación inferior fija: icono dentro de una «píldora» que se rellena al activarse.
class BottomNavigation extends StatelessWidget {
  const BottomNavigation({super.key, required this.indice, required this.onChanged});
  final int indice;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Paleta.blanco,
      border: Border(top: BorderSide(color: Paleta.linea)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 68,
        child: Row(
          children: [
            for (var i = 0; i < destinosNav.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == indice,
                  label: destinosNav[i].texto,
                  child: InkWell(
                    onTap: () => onChanged(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          width: 56,
                          height: 30,
                          decoration: BoxDecoration(
                            color: i == indice ? Paleta.verde.withValues(alpha: .12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            i == indice ? destinosNav[i].activo : destinosNav[i].icono,
                            size: 24,
                            color: i == indice ? Paleta.verde : Paleta.grisTexto,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          destinosNav[i].texto,
                          style: Tipo.boton.copyWith(
                            fontSize: 11,
                            fontWeight: i == indice ? FontWeight.w700 : FontWeight.w500,
                            color: i == indice ? Paleta.verde : Paleta.grisTexto,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Navegación lateral para tablet y escritorio: elementos con fondo relleno al activarse.
class SideNavigation extends StatelessWidget {
  const SideNavigation({super.key, required this.indice, required this.onChanged});
  final int indice;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    width: 236,
    decoration: const BoxDecoration(
      color: Paleta.blanco,
      border: Border(right: BorderSide(color: Paleta.linea)),
    ),
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),
          child: Text('MENÚ', style: Tipo.sobretitulo),
        ),
        for (var i = 0; i < destinosNav.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              button: true,
              selected: i == indice,
              label: destinosNav[i].texto,
              child: InkWell(
                onTap: () => onChanged(i),
                borderRadius: BorderRadius.circular(radioEditorial),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                  decoration: BoxDecoration(
                    color: i == indice ? Paleta.verde.withValues(alpha: .1) : Colors.transparent,
                    borderRadius: BorderRadius.circular(radioEditorial),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        i == indice ? destinosNav[i].activo : destinosNav[i].icono,
                        size: 22,
                        color: i == indice ? Paleta.verde : Paleta.grisTexto,
                      ),
                      const SizedBox(width: 14),
                      Flexible(
                        child: Text(
                          destinosNav[i].texto,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Tipo.nombre.copyWith(
                            fontSize: 15,
                            fontWeight: i == indice ? FontWeight.w700 : FontWeight.w500,
                            color: i == indice ? Paleta.verde : Paleta.grisTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
