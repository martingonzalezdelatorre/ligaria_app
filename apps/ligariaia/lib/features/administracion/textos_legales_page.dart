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
          child: _ListaTextos(
            lista: lista,
            onEditar: (t) => _abrirFormulario(context, ref, t),
            onActivo: (t, v) => _cambiarActivo(context, ref, t, v),
            onVersiones: (t) => _verVersiones(context, ref, t),
            onEliminar: (t) => _eliminar(context, ref, t),
          ),
        ),
      ),
    );
  }
}

/// Icono de cada proceso, para reconocerlo de un vistazo en listados y filtros.
IconData iconoProceso(String proceso) => switch (proceso) {
  'ALTA_JUGADOR' => Icons.person_add_alt_1_outlined,
  'INVITACION_TUTOR' => Icons.mail_outline,
  'INSCRIPCION_LIGA' => Icons.emoji_events_outlined,
  'USO_IMAGEN' => Icons.photo_camera_outlined,
  _ => Icons.description_outlined,
};

/// Listado con resumen (activos / inactivos), filtro por proceso y tarjetas. Se centra y limita su ancho
/// en tablet y escritorio.
class _ListaTextos extends StatefulWidget {
  const _ListaTextos({
    required this.lista,
    required this.onEditar,
    required this.onActivo,
    required this.onVersiones,
    required this.onEliminar,
  });
  final List<TextoLegal> lista;
  final void Function(TextoLegal) onEditar, onVersiones, onEliminar;
  final void Function(TextoLegal, bool) onActivo;

  @override
  State<_ListaTextos> createState() => _ListaTextosState();
}

class _ListaTextosState extends State<_ListaTextos> {
  String? _filtro;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final lista = widget.lista;
    final activos = lista.where((t) => t.activo).length;
    final visibles = _filtro == null
        ? lista
        : lista.where((t) => t.proceso == _filtro).toList();
    final ancha = MediaQuery.sizeOf(context).width >= Pantalla.media;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: ancha ? 960 : 720),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                l.textosLegalesAyuda,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
            if (lista.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: _Resumen(
                      key: const Key('resumen-activos'),
                      icono: Icons.check_circle_outline,
                      color: cs.primary,
                      numero: activos,
                      etiqueta: l.textoActivo,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Resumen(
                      key: const Key('resumen-inactivos'),
                      icono: Icons.pause_circle_outline,
                      color: cs.outline,
                      numero: lista.length - activos,
                      etiqueta: l.textoInactivo,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      key: const Key('filtro-todos'),
                      label: Text(l.filtroTodos),
                      selected: _filtro == null,
                      onSelected: (_) => setState(() => _filtro = null),
                    ),
                    for (final p in procesosTextoLegal) ...[
                      const SizedBox(width: 8),
                      ChoiceChip(
                        key: Key('filtro-$p'),
                        avatar: Icon(iconoProceso(p), size: 18),
                        label: Text(etiquetaProceso(context, p)),
                        selected: _filtro == p,
                        onSelected: (s) =>
                            setState(() => _filtro = s ? p : null),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (lista.isEmpty)
              EstadoVacio(
                icono: Icons.gavel_outlined,
                texto: l.sinTextosLegales,
              )
            else if (visibles.isEmpty)
              EstadoVacio(
                icono: Icons.filter_alt_off_outlined,
                texto: l.sinTextosLegales,
              ),
            for (final t in visibles)
              _TarjetaTexto(
                key: Key('texto-legal-${t.id}'),
                texto: t,
                onEditar: () => widget.onEditar(t),
                onActivo: (v) => widget.onActivo(t, v),
                onVersiones: () => widget.onVersiones(t),
                onEliminar: () => widget.onEliminar(t),
              ),
          ],
        ),
      ),
    );
  }
}

/// Cifra grande con su etiqueta: cuántos textos hay activos e inactivos.
class _Resumen extends StatelessWidget {
  const _Resumen({
    super.key,
    required this.icono,
    required this.color,
    required this.numero,
    required this.etiqueta,
  });
  final IconData icono;
  final Color color;
  final int numero;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icono, color: color),
          const SizedBox(width: 10),
          Text(
            '$numero',
            style: tema.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              etiqueta,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

/// Un texto legal: franja de color según esté activo, icono del proceso, datos en etiquetas y el interruptor.
/// En móvil el interruptor pasa a una fila propia debajo; en tablet y escritorio queda a la derecha.
class _TarjetaTexto extends StatelessWidget {
  const _TarjetaTexto({
    super.key,
    required this.texto,
    required this.onEditar,
    required this.onActivo,
    required this.onVersiones,
    required this.onEliminar,
  });
  final TextoLegal texto;
  final VoidCallback onEditar, onVersiones, onEliminar;
  final ValueChanged<bool> onActivo;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final t = texto;
    final compacta = MediaQuery.sizeOf(context).width < Pantalla.compacta;
    final color = t.activo ? cs.primary : cs.outline;

    final interruptor = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t.activo ? l.textoActivo : l.textoInactivo,
          style: tema.textTheme.labelLarge?.copyWith(color: color),
        ),
        const SizedBox(width: 4),
        Switch(
          key: Key('activo-${t.id}'),
          value: t.activo,
          onChanged: onActivo,
        ),
      ],
    );
    final menu = PopupMenuButton<String>(
      key: Key('menu-texto-${t.id}'),
      tooltip: '',
      onSelected: (a) {
        if (a == 'editar') {
          onEditar();
        } else if (a == 'versiones') {
          onVersiones();
        } else if (a == 'eliminar') {
          onEliminar();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'editar',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.edit_outlined),
            title: Text(l.editarTextoLegal),
          ),
        ),
        PopupMenuItem(
          value: 'versiones',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: Text(l.historialVersiones),
          ),
        ),
        PopupMenuItem(
          value: 'eliminar',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.delete_outline, color: cs.error),
            title: Text(l.eliminarTexto),
          ),
        ),
      ],
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onEditar,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: color),
              Expanded(
                child: Opacity(
                  opacity: t.activo ? 1 : 0.78,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                iconoProceso(t.proceso),
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.titulo,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: tema.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    etiquetaProceso(context, t.proceso),
                                    style: tema.textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!compacta) interruptor,
                            menu,
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(
                                Icons.layers_outlined,
                                size: 16,
                              ),
                              label: Text(l.textoVersion(t.version)),
                            ),
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(Icons.draw_outlined, size: 16),
                              label: Text(l.textoFirmas(t.aceptaciones)),
                            ),
                            if (t.obligatorio)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                avatar: const Icon(
                                  Icons.priority_high,
                                  size: 16,
                                ),
                                label: Text(l.textoObligatorio),
                              ),
                          ],
                        ),
                        if (compacta) ...[
                          const Divider(height: 16),
                          Align(
                            alignment: Alignment.centerRight,
                            child: interruptor,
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
    final compacta = MediaQuery.sizeOf(context).width < Pantalla.compacta;
    final cs = tema.colorScheme;
    final titulo = t == null ? l.nuevoTextoLegal : l.editarTextoLegal;

    final campos = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('texto-titulo'),
          controller: _titulo,
          maxLength: 200,
          decoration: InputDecoration(
            labelText: l.textoLegalTitulo,
            prefixIcon: const Icon(Icons.title),
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: const Key('texto-proceso'),
          initialValue: _proceso,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l.textoLegalProceso,
            prefixIcon: Icon(iconoProceso(_proceso)),
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final p in procesosTextoLegal)
              DropdownMenuItem(
                value: p,
                child: Row(
                  children: [
                    Icon(iconoProceso(p), size: 18),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        etiquetaProceso(context, p),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: (v) => setState(() => _proceso = v ?? _proceso),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('texto-contenido'),
          controller: _contenido,
          minLines: compacta ? 10 : 8,
          maxLines: compacta ? 20 : 16,
          decoration: InputDecoration(
            labelText: l.textoLegalContenido,
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: cs.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              SwitchListTile(
                key: const Key('texto-activo'),
                title: Text(_activo ? l.textoActivo : l.textoInactivo),
                secondary: Icon(
                  _activo
                      ? Icons.check_circle_outline
                      : Icons.pause_circle_outline,
                ),
                value: _activo,
                onChanged: (v) => setState(() => _activo = v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                key: const Key('texto-obligatorio'),
                title: Text(l.textoObligatorio),
                secondary: const Icon(Icons.priority_high),
                value: _obligatorio,
                onChanged: (v) => setState(() => _obligatorio = v),
              ),
            ],
          ),
        ),
        if (t != null && t.aceptaciones > 0 && _cambiaContenido)
          Container(
            key: const Key('aviso-nueva-version'),
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.tertiaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: cs.onTertiaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l.textoAvisoNuevaVersion(t.aceptaciones, t.version + 1),
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: cs.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: cs.error)),
          ),
      ],
    );

    final cancelar = TextButton(
      onPressed: _ocupado ? null : () => Navigator.pop(context, false),
      child: Text(l.cancelar),
    );
    final guardar = FilledButton(
      key: const Key('guardar-texto-legal'),
      onPressed: _ocupado ? null : _guardar,
      child: Text(l.guardar),
    );

    // Móvil: pantalla completa con la barra de acciones abajo. Tablet y escritorio: ventana centrada.
    if (compacta) {
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(titulo),
            leading: CloseButton(
              onPressed: _ocupado ? null : () => Navigator.pop(context, false),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: campos,
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _ocupado
                          ? null
                          : () => Navigator.pop(context, false),
                      child: Text(l.cancelar),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: guardar),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(child: campos),
      ),
      actions: [cancelar, guardar],
    );
  }
}
