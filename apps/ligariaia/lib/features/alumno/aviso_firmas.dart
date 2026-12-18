import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/auth.dart';
import '../../data/derechos_repository.dart';
import '../../data/textos_legales_repository.dart';
import '../administracion/textos_legales_page.dart' show etiquetaProceso;
import 'alumno_providers.dart';

/// Un documento que una madre, padre o tutor tiene que leer y firmar para un hijo.
class FirmaPendiente {
  const FirmaPendiente({
    required this.clave,
    required this.jugadorId,
    required this.jugadorNombre,
    required this.titulo,
    required this.contenido,
    this.etiqueta,
    this.textoId,
    this.version = 0,
  });

  /// Único por documento y jugador.
  final String clave;
  final String jugadorId, jugadorNombre, titulo, contenido;

  /// Proceso del texto legal; null si es el consentimiento clásico del menor de 14 años.
  final String? etiqueta;

  /// Null en el consentimiento clásico.
  final String? textoId;
  final int version;
  bool get esTextoLegal => textoId != null;
}

/// Lo que me falta por firmar: los textos legales activos de las escuelas de mis hijos (también las versiones
/// nuevas de textos ya firmados) y el consentimiento de los menores de 14 años que aún está pendiente.
/// Si el servidor falla no se molesta a nadie.
final firmasPendientesProvider =
    FutureProvider.autoDispose<List<FirmaPendiente>>((ref) async {
      final res = <FirmaPendiente>[];
      try {
        for (final t
            in await ref.watch(textosLegalesRepositoryProvider).pendientes()) {
          res.add(
            FirmaPendiente(
              clave: '${t.jugadorId}/${t.textoId}',
              jugadorId: t.jugadorId,
              jugadorNombre: t.jugadorNombre,
              titulo: t.titulo,
              contenido: t.contenido,
              etiqueta: t.proceso,
              textoId: t.textoId,
              version: t.version,
            ),
          );
        }
      } catch (_) {}
      try {
        final estados = await ref.watch(misConsentimientosProvider.future);
        final fichas = await ref.watch(misFichasProvider.future);
        for (final f in fichas.where((f) => f.relacion == 'tutor')) {
          final e = estados[f.jugadorId];
          if (e == null || !e.requerido || e.estado != 'pendiente') continue;
          res.add(
            FirmaPendiente(
              clave: '${f.jugadorId}/consentimiento',
              jugadorId: f.jugadorId,
              jugadorNombre: f.nombreCompleto,
              titulo: l10nActual.consentTitulo,
              contenido: l10nActual.consentTexto(
                f.escuela ?? l10nActual.sinOrganizacion,
                f.nombreCompleto,
              ),
            ),
          );
        }
      } catch (_) {}
      return res;
    });

/// Usuarios a los que ya se les abrió el aviso en esta sesión: se abre solo una vez, y luego queda el banner.
final _avisados = <String>{};

/// Solo para tests: olvida a quién se avisó ya.
@visibleForTesting
void reiniciarAvisoFirmas() => _avisados.clear();

/// Envuelve el área de familia: si faltan documentos por firmar muestra un banner arriba y, al entrar, abre
/// una vez el panel de firma. El diseño del panel cambia según el ancho: pantalla completa en el móvil, ventana
/// centrada en la tablet y lista + lector en pantallas anchas (escritorio y web).
class AvisoFirmas extends ConsumerStatefulWidget {
  const AvisoFirmas({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AvisoFirmas> createState() => _AvisoFirmasState();
}

class _AvisoFirmasState extends ConsumerState<AvisoFirmas> {
  void _abrirSiToca(List<FirmaPendiente> pendientes) {
    if (pendientes.isEmpty) return;
    final quien = ref.read(authRepositoryProvider).email ?? '';
    if (!_avisados.add(quien)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) mostrarPanelFirmas(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pendientes = ref.watch(firmasPendientesProvider).value ?? const [];
    _abrirSiToca(pendientes);
    if (pendientes.isEmpty) return widget.child;
    return Column(
      children: [
        _Banner(n: pendientes.length),
        Expanded(child: widget.child),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.n});
  final int n;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final compacto = MediaQuery.sizeOf(context).width < Pantalla.compacta;
    final boton = FilledButton.icon(
      key: const Key('revisar-firmas'),
      icon: const Icon(Icons.edit_document),
      label: Text(l.firmaRevisar),
      onPressed: () => mostrarPanelFirmas(context),
    );
    final texto = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.firmaAvisoTitulo(n),
          style: tema.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        if (!compacto) ...[
          const SizedBox(height: 2),
          Text(l.firmaAvisoCuerpo, style: tema.textTheme.bodySmall),
        ],
      ],
    );
    final cs = tema.colorScheme;
    // Un icono en círculo: llama la atención sin el rojo de un error, porque no lo es.
    final icono = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: cs.tertiary.withValues(alpha: .18),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.edit_document, color: cs.tertiary),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(compacto ? 8 : 16, 8, compacto ? 8 : 16, 0),
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Pantalla.contenidoMax),
          child: Card(
            key: const Key('banner-firmas'),
            color: cs.tertiaryContainer.withValues(alpha: .6),
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: cs.tertiary.withValues(alpha: .35)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: compacto
                  // Móvil: el botón ocupa todo el ancho, debajo del mensaje.
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            icono,
                            const SizedBox(width: 10),
                            Expanded(child: texto),
                          ],
                        ),
                        const SizedBox(height: 10),
                        boton,
                      ],
                    )
                  // Tablet, escritorio y web: mensaje y botón en una sola fila.
                  : Row(
                      children: [
                        icono,
                        const SizedBox(width: 12),
                        Expanded(child: texto),
                        const SizedBox(width: 12),
                        boton,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Abre el panel de firma con el diseño que corresponde al ancho de la pantalla.
Future<void> mostrarPanelFirmas(BuildContext context) {
  final ancho = MediaQuery.sizeOf(context).width;
  if (ancho < Pantalla.compacta) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const _PanelFirmas(modo: _Modo.movil),
      ),
    );
  }
  final ancha = ancho >= Pantalla.media;
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: ancha ? 980 : 600,
          maxHeight: ancha ? 640 : 700,
        ),
        child: _PanelFirmas(modo: ancha ? _Modo.ancho : _Modo.tablet),
      ),
    ),
  );
}

enum _Modo { movil, tablet, ancho }

class _PanelFirmas extends ConsumerStatefulWidget {
  const _PanelFirmas({required this.modo});
  final _Modo modo;

  @override
  ConsumerState<_PanelFirmas> createState() => _PanelFirmasState();
}

class _PanelFirmasState extends ConsumerState<_PanelFirmas> {
  String? _seleccion;
  String? _ocupado;
  bool _fallo = false;

  Future<void> _aceptar(FirmaPendiente f) async {
    setState(() {
      _ocupado = f.clave;
      _fallo = false;
    });
    try {
      if (f.esTextoLegal) {
        await ref
            .read(textosLegalesRepositoryProvider)
            .aceptar(f.jugadorId, f.textoId!, f.version);
      } else {
        await ref
            .read(derechosRepositoryProvider)
            .darConsentimiento(f.jugadorId);
      }
      ref.invalidate(misConsentimientosProvider);
      ref.invalidate(textosPendientesProvider(f.jugadorId));
      ref.invalidate(firmasPendientesProvider);
      if (mounted) setState(() => _seleccion = null);
    } catch (_) {
      if (mounted) setState(() => _fallo = true);
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  void _cerrar() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(firmasPendientesProvider);
    final lista = async.value ?? const <FirmaPendiente>[];
    if (async.hasValue && lista.isEmpty) {
      return _TodoFirmado(modo: widget.modo, onCerrar: _cerrar);
    }
    final actual = lista.where((f) => f.clave == _seleccion).firstOrNull;
    final cuerpo = switch (widget.modo) {
      _Modo.ancho => _Ancho(
        lista: lista,
        actual: actual ?? (lista.isEmpty ? null : lista.first),
        ocupado: _ocupado,
        onElegir: (f) => setState(() => _seleccion = f.clave),
        onAceptar: _aceptar,
      ),
      _ => _Acordeon(lista: lista, ocupado: _ocupado, onAceptar: _aceptar),
    };
    final pie = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (_fallo)
          Expanded(
            child: Text(
              l.errTextoLegal,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        TextButton(
          key: const Key('firmas-mas-tarde'),
          onPressed: _cerrar,
          child: Text(l.firmaMasTarde),
        ),
      ],
    );
    final cabecera = Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
      child: Row(
        children: [
          Icon(
            Icons.edit_document,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l.firmaTituloPanel,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            icon: const Icon(Icons.close),
            onPressed: _cerrar,
          ),
        ],
      ),
    );

    // Móvil: pantalla completa con la acción «Más tarde» siempre a la vista, abajo.
    if (widget.modo == _Modo.movil) {
      return Scaffold(
        key: const Key('panel-firmas-movil'),
        appBar: AppBar(title: Text(l.firmaTituloPanel)),
        body: cuerpo,
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: pie,
          ),
        ),
      );
    }
    return Column(
      key: Key(
        widget.modo == _Modo.ancho
            ? 'panel-firmas-ancho'
            : 'panel-firmas-tablet',
      ),
      children: [
        cabecera,
        const Divider(height: 1),
        Expanded(child: cuerpo),
        const Divider(height: 1),
        Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: pie),
      ],
    );
  }
}

/// Círculo con la inicial del hijo o hija a quien pertenece el documento.
class _Inicial extends StatelessWidget {
  const _Inicial(this.nombre);
  final String nombre;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = nombre.trim();
    return CircleAvatar(
      backgroundColor: cs.primaryContainer,
      foregroundColor: cs.onPrimaryContainer,
      child: Text(n.isEmpty ? '?' : n.characters.first.toUpperCase()),
    );
  }
}

String _subtitulo(BuildContext context, FirmaPendiente f) {
  final l = context.l10n;
  return [
    l.firmaPara(f.jugadorNombre),
    if (f.etiqueta != null) etiquetaProceso(context, f.etiqueta!),
  ].join(' · ');
}

/// Móvil y tablet: lista de documentos que se despliegan para leerlos y firmarlos.
class _Acordeon extends StatelessWidget {
  const _Acordeon({
    required this.lista,
    required this.ocupado,
    required this.onAceptar,
  });
  final List<FirmaPendiente> lista;
  final String? ocupado;
  final ValueChanged<FirmaPendiente> onAceptar;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(l.firmaAvisoCuerpo, style: tema.textTheme.bodySmall),
        ),
        for (final f in lista)
          Card(
            key: Key('firma-${f.clave}'),
            child: ExpansionTile(
              initiallyExpanded: lista.length == 1,
              shape: const Border(),
              collapsedShape: const Border(),
              leading: _Inicial(f.jugadorNombre),
              title: Text(
                f.titulo,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(_subtitulo(context, f)),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // El texto va en un recuadro propio para distinguirlo de la tarjeta y poder leerlo con calma.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surfaceContainerHighest.withValues(
                      alpha: .5,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    f.contenido,
                    style: tema.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: Key('firmar-${f.clave}'),
                    icon: const Icon(Icons.check),
                    onPressed: ocupado == null ? () => onAceptar(f) : null,
                    label: Text(l.aceptoTexto),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Pantalla ancha (escritorio y web): lista a la izquierda y el documento seleccionado a la derecha.
class _Ancho extends StatelessWidget {
  const _Ancho({
    required this.lista,
    required this.actual,
    required this.ocupado,
    required this.onElegir,
    required this.onAceptar,
  });
  final List<FirmaPendiente> lista;
  final FirmaPendiente? actual;
  final String? ocupado;
  final ValueChanged<FirmaPendiente> onElegir;
  final ValueChanged<FirmaPendiente> onAceptar;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 300,
          child: ListView(
            padding: const EdgeInsets.all(8),
            children: [
              for (final f in lista)
                ListTile(
                  key: Key('firma-${f.clave}'),
                  selected: f.clave == actual?.clave,
                  selectedTileColor: tema.colorScheme.primary.withValues(
                    alpha: .12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: _Inicial(f.jugadorNombre),
                  title: Text(
                    f.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    _subtitulo(context, f),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => onElegir(f),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: actual == null
              ? Center(child: Text(l.firmaElige))
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(actual!.titulo, style: tema.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        _subtitulo(context, actual!),
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(18, 14, 6, 14),
                          decoration: BoxDecoration(
                            color: tema.colorScheme.surfaceContainerHighest
                                .withValues(alpha: .5),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Scrollbar(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(right: 12),
                              child: SelectableText(
                                actual!.contenido,
                                style: tema.textTheme.bodyLarge?.copyWith(
                                  height: 1.6,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          key: Key('firmar-${actual!.clave}'),
                          icon: const Icon(Icons.check),
                          onPressed: ocupado == null
                              ? () => onAceptar(actual!)
                              : null,
                          label: Text(l.aceptoTexto),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _TodoFirmado extends StatelessWidget {
  const _TodoFirmado({required this.modo, required this.onCerrar});
  final _Modo modo;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cuerpo = Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: .12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.verified_user_outlined,
                size: 48,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l.firmaTodoListo,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('firmas-cerrar'),
              onPressed: onCerrar,
              child: Text(MaterialLocalizations.of(context).closeButtonLabel),
            ),
          ],
        ),
      ),
    );
    return modo == _Modo.movil
        ? Scaffold(
            appBar: AppBar(title: Text(l.firmaTituloPanel)),
            body: cuerpo,
          )
        : SizedBox(height: 320, child: cuerpo);
  }
}
