import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/idioma.dart';
import '../../data/derechos_repository.dart';
import 'consentimiento_texto.dart';

/// Abre el consentimiento de cada menor pendiente, uno tras otro, a pantalla completa.
/// Se detiene si la persona sale sin confirmar.
Future<void> abrirConsentimientos(
  BuildContext context,
  List<ConsentimientoEstado> pendientes,
) async {
  final navegador = Navigator.of(context, rootNavigator: true);
  for (final c in pendientes) {
    final dado = await navegador.push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => ConsentimientoPage(menor: c),
      ),
    );
    if (dado != true) return;
  }
}

/// Documento de consentimiento de la madre, padre o tutor legal para los datos de un menor de 14 años.
class ConsentimientoPage extends ConsumerStatefulWidget {
  const ConsentimientoPage({super.key, required this.menor});
  final ConsentimientoEstado menor;

  @override
  ConsumerState<ConsentimientoPage> createState() => _ConsentimientoPageState();
}

class _ConsentimientoPageState extends ConsumerState<ConsentimientoPage> {
  bool _leido = false, _ocupado = false;

  @override
  void initState() {
    super.initState();
    // El aviso «consentimiento registrado» del menor anterior no debe tapar el botón de este documento.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).removeCurrentSnackBar();
    });
  }

  Future<void> _dar() async {
    final l = context.l10n;
    final mensajero = ScaffoldMessenger.of(context);
    final navegador = Navigator.of(context);
    setState(() => _ocupado = true);
    try {
      await ref
          .read(derechosRepositoryProvider)
          .darConsentimiento(widget.menor.jugadorId);
      ref.invalidate(misConsentimientosProvider);
      mensajero.showSnackBar(SnackBar(content: Text(l.consentGuardado)));
      navegador.pop(true);
    } catch (_) {
      mensajero.showSnackBar(SnackBar(content: Text(l.errConsentimiento)));
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final c = widget.menor;
    final idioma = Localizations.localeOf(context).languageCode;
    final traducido = idiomasTextoConsentimiento.contains(idioma);
    final lang = traducido ? idioma : 'es';
    final datos = DatosConsentimiento(
      menor: c.nombreCompleto,
      escuela: c.escuela ?? l.sinOrganizacion,
      cif: c.escuelaCif,
      direccion: c.escuelaDireccion,
      email: c.escuelaEmail,
    );
    final secciones = seccionesConsentimiento(lang, datos);

    return Scaffold(
      appBar: AppBar(title: Text(l.consentPagTitulo)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Scrollbar(
                child: ListView(
                  key: const Key('consentimiento-texto'),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  color: cs.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    c.escuela ?? '',
                                    style: tema.textTheme.labelLarge?.copyWith(
                                      color: cs.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              tituloConsentimiento(lang),
                              style: tema.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 12),
                            Card(
                              margin: EdgeInsets.zero,
                              child: ListTile(
                                leading: const Icon(Icons.child_care_outlined),
                                title: Text(c.nombreCompleto),
                                subtitle: Text(c.escuela ?? ''),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              introConsentimiento(lang, datos),
                              style: tema.textTheme.bodyMedium,
                            ),
                            for (final s in secciones) ...[
                              const SizedBox(height: 18),
                              Text(s.titulo, style: tema.textTheme.titleMedium),
                              for (final p in s.parrafos)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    p,
                                    style: tema.textTheme.bodyMedium?.copyWith(
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                            ],
                            const SizedBox(height: 18),
                            Text(
                              l.consentVersion(versionTextoConsentimiento),
                              style: tema.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            if (!traducido)
                              Text(
                                l.consentSoloEs,
                                style: tema.textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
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
            Material(
              elevation: 8,
              color: cs.surface,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CheckboxListTile(
                          key: const Key('consentimiento-leido'),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _leido,
                          onChanged: _ocupado
                              ? null
                              : (v) => setState(() => _leido = v ?? false),
                          title: Text(
                            l.consentLeido(c.nombreCompleto),
                            style: tema.textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            TextButton(
                              key: const Key('consentimiento-ahora-no'),
                              onPressed: _ocupado
                                  ? null
                                  : () => Navigator.of(context).pop(false),
                              child: Text(l.consentAhoraNo),
                            ),
                            const Spacer(),
                            FilledButton(
                              key: const Key('consentimiento-confirmar'),
                              onPressed: _leido && !_ocupado ? _dar : null,
                              child: Text(l.consentConfirmar),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
