import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/api.dart';
import '../../core/widgets.dart';
import '../../data/textos_legales_repository.dart';

/// Etiqueta legible del proceso en el que se envía un texto.
String etiquetaProceso(BuildContext context, String proceso) {
  final l = context.l10n;
  return switch (proceso) {
    'ALTA_JUGADOR' => l.procesoAltaJugador,
    'INVITACION_TUTOR' => l.procesoInvitacionTutor,
    'INSCRIPCION_LIGA' => l.procesoInscripcionLiga,
    'USO_IMAGEN' => l.procesoUsoImagen,
    _ => proceso,
  };
}

/// Administración → Textos legales: los textos que reciben y firman madres, padres y tutores.
class TextosLegalesPage extends ConsumerWidget {
  const TextosLegalesPage({super.key, required this.orgId});
  final String orgId;

  Future<void> _error(BuildContext context, Object e) async {
    final l = context.l10n;
    final msg = e is ApiException && e.codigo == 'TEXTO_CON_ACEPTACIONES'
        ? e.mensaje
        : l.errTextoLegal;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _abrirFormulario(
    BuildContext context,
    WidgetRef ref, [
    TextoLegal? texto,
  ]) async {
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => _FormularioTexto(orgId: orgId, texto: texto),
    );
    if (guardado == true) {
      ref.invalidate(textosLegalesProvider(orgId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.textoLegalGuardado)),
        );
      }
    }
  }

  Future<void> _cambiarActivo(
    BuildContext context,
    WidgetRef ref,
    TextoLegal t,
    bool activo,
  ) async {
    try {
      await ref
          .read(textosLegalesRepositoryProvider)
          .cambiarActivo(t.id, activo);
      ref.invalidate(textosLegalesProvider(orgId));
    } catch (e) {
      if (context.mounted) await _error(context, e);
    }
  }

  Future<void> _eliminar(
    BuildContext context,
    WidgetRef ref,
    TextoLegal t,
  ) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.eliminarTexto),
        content: Text(l.confirmarEliminarTexto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancelar),
          ),
          FilledButton(
            key: const Key('confirmar-eliminar-texto'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.eliminarTexto),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(textosLegalesRepositoryProvider).eliminar(t.id);
      ref.invalidate(textosLegalesProvider(orgId));
    } catch (e) {
      if (context.mounted) await _error(context, e);
    }
  }

  Future<void> _verVersiones(
    BuildContext context,
    WidgetRef ref,
    TextoLegal t,
  ) async {
    final l = context.l10n;
    List<TextoLegalVersion> versiones;
    try {
      versiones = await ref
          .read(textosLegalesRepositoryProvider)
          .versiones(t.id);
    } catch (e) {
      if (context.mounted) await _error(context, e);
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.historialVersiones),
        content: SizedBox(
          width: 520,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final v in versiones)
                ExpansionTile(
                  title: Text(
                    '${l.textoVersion(v.version)} · ${fechaLarga(v.creadoEn)}',
                  ),
                  subtitle: Text(v.titulo),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [SelectableText(v.contenido)],
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.textosLegalesTitulo)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('anadir-texto-legal'),
        onPressed: () => _abrirFormulario(context, ref),
        icon: const Icon(Icons.add),
        label: Text(l.anadirTextoLegal),
      ),
      body: AsyncView<List<TextoLegal>>(
        value: ref.watch(textosLegalesProvider(orgId)),
        onRetry: () => ref.invalidate(textosLegalesProvider(orgId)),
        builder: (lista) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(textosLegalesProvider(orgId)),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                child: Text(
                  l.textosLegalesAyuda,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (lista.isEmpty)
                EstadoVacio(
                  icono: Icons.gavel_outlined,
                  texto: l.sinTextosLegales,
                ),
              for (final t in lista)
                Card(
                  key: Key('texto-legal-${t.id}'),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _abrirFormulario(context, ref, t),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.titulo,
                                  style: tema.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: const Icon(
                                        Icons.send_outlined,
                                        size: 16,
                                      ),
                                      label: Text(
                                        etiquetaProceso(context, t.proceso),
                                      ),
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(l.textoVersion(t.version)),
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        l.textoFirmas(t.aceptaciones),
                                      ),
                                    ),
                                    if (t.obligatorio)
                                      Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(l.textoObligatorio),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              key: Key('activo-${t.id}'),
                              value: t.activo,
                              onChanged: (v) =>
                                  _cambiarActivo(context, ref, t, v),
                            ),
                            Text(
                              t.activo ? l.textoActivo : l.textoInactivo,
                              style: tema.textTheme.labelSmall,
                            ),
                          ],
                        ),
                        PopupMenuButton<String>(
                          key: Key('menu-texto-${t.id}'),
                          onSelected: (a) {
                            if (a == 'editar') {
                              _abrirFormulario(context, ref, t);
                            } else if (a == 'versiones') {
                              _verVersiones(context, ref, t);
                            } else if (a == 'eliminar') {
                              _eliminar(context, ref, t);
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'editar',
                              child: Text(l.editarTextoLegal),
                            ),
                            PopupMenuItem(
                              value: 'versiones',
                              child: Text(l.historialVersiones),
                            ),
                            PopupMenuItem(
                              value: 'eliminar',
                              child: Text(l.eliminarTexto),
                            ),
                          ],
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

/// Alta y edición de un texto legal. Si ya tiene firmas, avisa de que se creará una versión nueva.
class _FormularioTexto extends ConsumerStatefulWidget {
  const _FormularioTexto({required this.orgId, this.texto});
  final String orgId;
  final TextoLegal? texto;

  @override
  ConsumerState<_FormularioTexto> createState() => _FormularioTextoState();
}

class _FormularioTextoState extends ConsumerState<_FormularioTexto> {
  late final _titulo = TextEditingController(text: widget.texto?.titulo);
  late final _contenido = TextEditingController(text: widget.texto?.contenido);
  late String _proceso = widget.texto?.proceso ?? procesosTextoLegal.first;
  late bool _activo = widget.texto?.activo ?? true;
  late bool _obligatorio = widget.texto?.obligatorio ?? true;
  bool _ocupado = false;
  String? _error;

  @override
  void dispose() {
    _titulo.dispose();
    _contenido.dispose();
    super.dispose();
  }

  bool get _cambiaContenido =>
      widget.texto != null &&
      (_titulo.text.trim() != widget.texto!.titulo ||
          _contenido.text.trim() != widget.texto!.contenido);

  Future<void> _guardar() async {
    final l = context.l10n;
    if (_titulo.text.trim().isEmpty || _contenido.text.trim().isEmpty) {
      setState(() => _error = l.textoLegalCamposObligatorios);
      return;
    }
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await ref
          .read(textosLegalesRepositoryProvider)
          .guardar(
            widget.orgId,
            id: widget.texto?.id,
            titulo: _titulo.text.trim(),
            contenido: _contenido.text.trim(),
            proceso: _proceso,
            activo: _activo,
            obligatorio: _obligatorio,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _error = l.errTextoLegal;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final t = widget.texto;
    return AlertDialog(
      title: Text(t == null ? l.nuevoTextoLegal : l.editarTextoLegal),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('texto-titulo'),
                controller: _titulo,
                maxLength: 200,
                decoration: InputDecoration(labelText: l.textoLegalTitulo),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: const Key('texto-proceso'),
                initialValue: _proceso,
                decoration: InputDecoration(labelText: l.textoLegalProceso),
                items: [
                  for (final p in procesosTextoLegal)
                    DropdownMenuItem(
                      value: p,
                      child: Text(etiquetaProceso(context, p)),
                    ),
                ],
                onChanged: (v) => setState(() => _proceso = v ?? _proceso),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('texto-contenido'),
                controller: _contenido,
                minLines: 8,
                maxLines: 16,
                decoration: InputDecoration(
                  labelText: l.textoLegalContenido,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              SwitchListTile(
                key: const Key('texto-activo'),
                contentPadding: EdgeInsets.zero,
                title: Text(_activo ? l.textoActivo : l.textoInactivo),
                value: _activo,
                onChanged: (v) => setState(() => _activo = v),
              ),
              SwitchListTile(
                key: const Key('texto-obligatorio'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.textoObligatorio),
                value: _obligatorio,
                onChanged: (v) => setState(() => _obligatorio = v),
              ),
              if (t != null && t.aceptaciones > 0 && _cambiaContenido)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l.textoAvisoNuevaVersion(t.aceptaciones, t.version + 1),
                    key: const Key('aviso-nueva-version'),
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.tertiary,
                    ),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(color: tema.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _ocupado ? null : () => Navigator.pop(context, false),
          child: Text(l.cancelar),
        ),
        FilledButton(
          key: const Key('guardar-texto-legal'),
          onPressed: _ocupado ? null : _guardar,
          child: Text(l.guardar),
        ),
      ],
    );
  }
}
