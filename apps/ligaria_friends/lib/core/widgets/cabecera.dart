import 'package:flutter/material.dart';
import '../l10n/textos.dart';
import '../theme/paleta.dart';
import '../theme/tipo.dart';
import 'jugador_widgets.dart';

/// Campana lineal con punto terracota cuando hay avisos sin leer.
class NotificationIndicator extends StatelessWidget {
  const NotificationIndicator({super.key, required this.cantidad, required this.onTap});
  final int cantidad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: cantidad > 0 ? 'Notificaciones, $cantidad sin leer' : 'Notificaciones',
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(Icons.notifications_none_rounded, size: 24, color: Paleta.blanco),
            Positioned(
              top: 9,
              right: 9,
              child: AnimatedScale(
                scale: cantidad > 0 ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 8, minHeight: 8),
                  padding: cantidad > 9 ? const EdgeInsets.symmetric(horizontal: 3) : EdgeInsets.zero,
                  decoration: BoxDecoration(color: Paleta.terracota, borderRadius: BorderRadius.circular(8)),
                  child: cantidad > 1
                      ? Text(
                          cantidad > 99 ? '99+' : '$cantidad',
                          style: const TextStyle(fontSize: 9, color: Paleta.blanco, fontWeight: FontWeight.w600, height: 1.2),
                          textAlign: TextAlign.center,
                        )
                      : const SizedBox(width: 8, height: 8),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Marca tipográfica «Ligaria. FRIENDS».
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.tam = 20});
  final double tam;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Ligaria Friends',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(T.marca, style: Tipo.titulo(tam, color: Paleta.blanco)),
        const SizedBox(width: 5),
        Text(
          T.marcaSub,
          style: Tipo.titulo(tam, color: Paleta.blanco).copyWith(fontWeight: FontWeight.w400),
        ),
      ],
    ),
  );
}

/// Cabecera verde del móvil: menú, marca, notificaciones y avatar.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.nombreUsuario,
    required this.avisos,
    required this.onNotificaciones,
    required this.onPerfil,
    required this.onMenu,
    this.fotoUrl,
  });
  final String nombreUsuario;
  final String? fotoUrl;
  final int avisos;
  final VoidCallback onNotificaciones, onPerfil, onMenu;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Row(
      children: [
        IconButton(
          tooltip: 'Menú',
          onPressed: onMenu,
          icon: const Icon(Icons.menu, color: Paleta.blanco),
        ),
        const SizedBox(width: 4),
        const Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: Wordmark()),
          ),
        ),
        NotificationIndicator(cantidad: avisos, onTap: onNotificaciones),
        const SizedBox(width: 6),
        Semantics(
          button: true,
          label: 'Tu perfil',
          excludeSemantics: true,
          onTap: onPerfil,
          child: InkWell(
            onTap: onPerfil,
            child: PlayerAvatar(nombre: nombreUsuario, fotoUrl: fotoUrl, tam: 34, fondo: Paleta.blanco, tinta: Paleta.verde),
          ),
        ),
      ],
    ),
  );
}
