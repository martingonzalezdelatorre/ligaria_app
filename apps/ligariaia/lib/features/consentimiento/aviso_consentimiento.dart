import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/idioma.dart';
import '../../data/derechos_repository.dart';
import 'consentimiento_page.dart';

String _nombres(List<ConsentimientoEstado> l) =>
    l.map((c) => c.nombre).join(', ');

/// Al entrar, si a la persona le faltan consentimientos de menores a su cargo, lo primero que ve es un
/// aviso con la opción de leerlos y darlos. Se muestra una vez por sesión; después queda el banner.
class PuertaConsentimiento extends ConsumerStatefulWidget {
  const PuertaConsentimiento({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<PuertaConsentimiento> createState() =>
      _PuertaConsentimientoState();
}

class _PuertaConsentimientoState extends ConsumerState<PuertaConsentimiento> {
  bool _mostrado = false;

  void _avisar(List<ConsentimientoEstado> pendientes) {
    if (_mostrado || pendientes.isEmpty) return;
    _mostrado = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final l = context.l10n;
      final ir = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          key: const Key('aviso-consentimiento'),
          icon: const Icon(Icons.gpp_maybe_outlined, size: 32),
          title: Text(l.consentAvisoTitulo),
          content: Text(l.consentAvisoTexto(_nombres(pendientes))),
          actions: [
            TextButton(
              key: const Key('aviso-consentimiento-mas-tarde'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.consentMasTarde),
            ),
            FilledButton(
              key: const Key('aviso-consentimiento-ir'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.consentIr),
            ),
          ],
        ),
      );
      if (ir == true && mounted) {
        await abrirConsentimientos(context, pendientes);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // También cubre el caso de que la lista llegue después del primer fotograma.
    ref.listen(consentimientosPendientesProvider, (_, p) => _avisar(p));
    _avisar(ref.read(consentimientosPendientesProvider));
    return widget.child;
  }
}

/// Franja fija bajo la barra mientras falte algún consentimiento.
class BannerConsentimiento extends ConsumerWidget {
  const BannerConsentimiento({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendientes = ref.watch(consentimientosPendientesProvider);
    if (pendientes.isEmpty) return const SizedBox.shrink();
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    return Material(
      key: const Key('banner-consentimiento'),
      color: cs.errorContainer,
      child: InkWell(
        onTap: () => abrirConsentimientos(context, pendientes),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.gpp_maybe_outlined, color: cs.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.consentBanner(_nombres(pendientes)),
                  style: TextStyle(
                    color: cs.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                l.consentIr,
                style: TextStyle(
                  color: cs.onErrorContainer,
                  decoration: TextDecoration.underline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
