import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets.dart';
import '../../data/categoria_edad.dart';
import '../../data/models.dart';
import '../../core/auth.dart';
import '../../data/derechos_repository.dart';
import '../consentimiento/consentimiento_page.dart';
import '../../data/tutores_repository.dart';
import 'alumno_providers.dart';
import '../escuela/escuela_providers.dart' show parseFecha, mensajeErrorEscuela;
import 'anadir_hijo.dart';
import 'textos_pendientes.dart';

int edadDe(DateTime nac, [DateTime? hoy]) {
  final h = hoy ?? DateTime.now();
  var e = h.year - nac.year;
  if (h.month < nac.month || (h.month == nac.month && h.day < nac.day)) e--;
  return e;
}

/// Pestaña «Mi ficha»: la propia y la de los menores a mi cargo.
class FichaTab extends ConsumerWidget {
  const FichaTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orgs = orgsComoTutor(
      ref.watch(pertenenciasProvider).value ?? const [],
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: orgs.isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('anadir-hijo'),
              onPressed: () => mostrarAnadirHijo(context, ref, orgs),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.anadirHijoBtn),
            ),
      body: AsyncView<List<Ficha>>(
        value: ref.watch(misFichasProvider),
        onRetry: () => ref.invalidate(misFichasProvider),
        builder: (fichas) {
          if (fichas.isEmpty) {
            return EstadoVacio(
              icono: Icons.badge_outlined,
              texto: orgs.isEmpty
                  ? context.l10n.sinFichas
                  : context.l10n.sinHijos,
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(misFichasProvider);
              await ref.read(misFichasProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                for (final f in fichas)
                  ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(f.nombreCompleto),
                    subtitle: Text(
                      '${f.escuela ?? context.l10n.sinOrganizacion} · ${f.relacion == 'tutor' ? context.l10n.tutelado : context.l10n.miFicha}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            FichaDetallePage(jugadorId: f.jugadorId),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Ficha de un jugador: datos deportivos y de contacto con su organización.
class FichaDetallePage extends ConsumerWidget {
  const FichaDetallePage({super.key, required this.jugadorId});
  final String jugadorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fichas = ref.watch(misFichasProvider);
    final f = fichas.value?.where((x) => x.jugadorId == jugadorId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(f?.nombreCompleto ?? context.l10n.ficha)),
      body: f == null
          ? AsyncView<List<Ficha>>(
              value: fichas,
              onRetry: () => ref.invalidate(misFichasProvider),
              builder: (_) => EstadoVacio(
                icono: Icons.badge_outlined,
                texto: context.l10n.fichaNoDisp,
              ),
            )
          : Pantalla.esAncha(context)
          ? _contenidoAncho(context, ref, f)
          : _contenido(context, ref, f),
    );
  }

  /// Versión para tablet, navegador y escritorio: ficha a la izquierda y datos a la derecha.
  /// El móvil sigue usando [_contenido].
  Widget _contenidoAncho(BuildContext context, WidgetRef ref, Ficha f) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final nac = f.fechaNacimiento;
    final equipos = ref.watch(misEquiposProvider).value ?? const <MiEquipo>[];
    final suyos = equipos
        .where((e) => e.rol != 'entrenador')
        .map((e) => e.equipo)
        .toSet();
    final partes = f.nombreCompleto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2);
    final iniciales = partes.isEmpty
        ? '?'
        : partes.map((p) => p[0].toUpperCase()).join();
    final esTutor = f.relacion == 'tutor';
    final editable = esTutor && (nac == null || edadDe(nac) < 18);

    Widget dato(IconData i, String etiqueta, String valor) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(i, size: 20, color: cs.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(valor, style: tema.textTheme.titleMedium),
              ],
            ),
          ),
        ],
      ),
    );

    final datos = <Widget>[
      if (suyos.isNotEmpty)
        dato(Icons.groups_outlined, l.equipos, suyos.join(' · ')),
    ];

    final perfil = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: cs.primaryContainer,
              child: Text(
                iniciales,
                style: tema.textTheme.headlineSmall?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              f.nombreCompleto,
              style: tema.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              f.escuela ?? l.sinOrganizacion,
              style: tema.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Insignia(esTutor ? l.tutelado : l.miFicha, color: cs.primary),
                if (nac != null)
                  Insignia(categoriaPorEdad(nac), color: cs.secondary),
              ],
            ),
            if (editable) ...[
              const Divider(height: 32),
              TextButton.icon(
                key: const Key('borrar-hijo'),
                style: TextButton.styleFrom(
                  foregroundColor: cs.error,
                  minimumSize: const Size.fromHeight(44),
                ),
                icon: const Icon(Icons.delete_outline),
                label: Text(l.eliminarFicha),
                onPressed: () => _borrar(context, ref, f),
              ),
            ],
          ],
        ),
      ),
    );

    final derecha = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _FormularioFicha(
              key: ValueKey(
                '${f.jugadorId}|${f.nombre}|${f.apellidos}|${f.fechaNacimiento}|${f.nivel}|${f.manoDominante}|${f.genero}',
              ),
              ficha: f,
              editable: editable,
              solo: datos,
            ),
          ),
        ),
        if (esTutor && nac != null && edadDe(nac) < 14)
          _TarjetaConsentimiento(ficha: f),
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            l.privacidadAjena,
            style: tema.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );

    return SingleChildScrollView(
      child: ContenidoCentrado(
        maxAncho: 1100,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 320, child: perfil),
              const SizedBox(width: 28),
              Expanded(child: derecha),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _borrar(BuildContext context, WidgetRef ref, Ficha f) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(context.l10n.eliminarFicha),
        content: Text(context.l10n.eliminarFichaAviso(f.nombreCompleto)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(context.l10n.cancelar),
          ),
          FilledButton(
            key: const Key('confirmar-borrar-hijo'),
            onPressed: () => Navigator.pop(d, true),
            child: Text(context.l10n.eliminarFicha),
          ),
        ],
      ),
    );
    if (si != true || !context.mounted) return;
    final l = context.l10n;
    final mensajero = ScaffoldMessenger.of(context);
    final navegador = Navigator.of(context);
    try {
      await ref.read(tutoresRepositoryProvider).borrarHijo(f.jugadorId);
      navegador.pop();
      ref.invalidate(misFichasProvider);
      mensajero.showSnackBar(SnackBar(content: Text(l.fichaEliminada)));
    } catch (e) {
      mensajero.showSnackBar(
        SnackBar(
          content: Text(
            e.toString().contains('ficha en uso')
                ? l.errFichaEnUso
                : l.errEliminarFicha,
          ),
        ),
      );
    }
  }

  Widget _contenido(BuildContext context, WidgetRef ref, Ficha f) {
    final tema = Theme.of(context);
    final nac = f.fechaNacimiento;
    final equipos = ref.watch(misEquiposProvider).value ?? const <MiEquipo>[];
    final suyos = equipos
        .where((e) => e.rol != 'entrenador')
        .map((e) => e.equipo)
        .toSet();
    Widget dato(IconData i, String etiqueta, String valor) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(i),
      title: Text(etiqueta, style: tema.textTheme.bodySmall),
      subtitle: Text(valor, style: tema.textTheme.bodyLarge),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(f.nombreCompleto, style: tema.textTheme.headlineSmall),
        Text(
          f.escuela ?? context.l10n.sinOrganizacion,
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        if (nac != null)
          dato(
            Icons.cake_outlined,
            context.l10n.edad,
            context.l10n.edadYFecha(edadDe(nac), fechaLarga(nac)),
          ),
        dato(Icons.leaderboard_outlined, context.l10n.nivel, f.nivel ?? '—'),
        dato(
          Icons.front_hand_outlined,
          context.l10n.manoDominante,
          etiquetaMano(f.manoDominante),
        ),
        dato(Icons.wc_outlined, context.l10n.genero, etiquetaGenero(f.genero)),
        if (suyos.isNotEmpty)
          dato(Icons.groups_outlined, context.l10n.equipos, suyos.join(' · ')),
        if (f.relacion == 'tutor' && nac != null && edadDe(nac) < 14)
          _TarjetaConsentimiento(ficha: f),
        if (f.relacion == 'tutor') TextosPendientes(jugadorId: f.jugadorId),
        if (f.relacion == 'tutor' && (nac == null || edadDe(nac) < 18)) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('editar-hijo'),
            icon: const Icon(Icons.edit_outlined),
            label: Text(context.l10n.editarFicha),
            onPressed: () => mostrarEditarHijo(context, ref, f),
          ),
          TextButton.icon(
            key: const Key('borrar-hijo'),
            icon: const Icon(Icons.delete_outline),
            label: Text(context.l10n.eliminarFicha),
            style: TextButton.styleFrom(
              foregroundColor: tema.colorScheme.error,
            ),
            onPressed: () => _borrar(context, ref, f),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            context.l10n.privacidadAjena,
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Consentimiento del tutor para el tratamiento de los datos de un menor de 14 años.
class _TarjetaConsentimiento extends ConsumerStatefulWidget {
  const _TarjetaConsentimiento({required this.ficha});
  final Ficha ficha;
  @override
  ConsumerState<_TarjetaConsentimiento> createState() =>
      _TarjetaConsentimientoState();
}

class _TarjetaConsentimientoState
    extends ConsumerState<_TarjetaConsentimiento> {
  bool _ocupado = false;

  Future<void> _cambiar(bool dar) async {
    final l = context.l10n;
    final mensajero = ScaffoldMessenger.of(context);
    setState(() => _ocupado = true);
    try {
      final repo = ref.read(derechosRepositoryProvider);
      final id = widget.ficha.jugadorId;
      if (dar) {
        await repo.darConsentimiento(id);
      } else {
        await repo.retirarConsentimiento(id);
      }
      ref.invalidate(misConsentimientosProvider);
      mensajero.showSnackBar(SnackBar(content: Text(l.consentGuardado)));
    } catch (_) {
      mensajero.showSnackBar(SnackBar(content: Text(l.errConsentimiento)));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final estados = ref.watch(misConsentimientosProvider).value;
    final e = estados?[widget.ficha.jugadorId];
    if (e == null)
      return const SizedBox.shrink(); // servidor sin migración 0028
    final ok = e.otorgado;
    return Card(
      key: const Key('tarjeta-consentimiento'),
      margin: const EdgeInsets.only(top: 8),
      color: ok ? null : cs.errorContainer.withValues(alpha: .4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  ok ? Icons.verified_user_outlined : Icons.gpp_maybe_outlined,
                  color: ok ? cs.primary : cs.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.consentTitulo,
                    style: tema.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l.consentTexto(
                widget.ficha.escuela ?? l.sinOrganizacion,
                widget.ficha.nombreCompleto,
              ),
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              ok
                  ? l.consentOtorgado(
                      fechaLarga(e.otorgadoEn ?? DateTime.now()),
                    )
                  : e.estado == 'retirado'
                  ? l.consentRetirado
                  : l.consentPendiente,
              style: tema.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: ok
                  ? TextButton(
                      key: const Key('retirar-consentimiento'),
                      onPressed: _ocupado ? null : () => _cambiar(false),
                      child: Text(l.retirarConsentimiento),
                    )
                  : FilledButton(
                      key: const Key('dar-consentimiento'),
                      onPressed: _ocupado
                          ? null
                          : () => abrirConsentimientos(context, [e]),
                      child: Text(l.consentIr),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Formulario en línea de la ficha (versión ancha): se corrige y se pulsa «Actualizar», sin ventana emergente.
/// Debajo van, solo de lectura, los datos que gestiona la escuela.
class _FormularioFicha extends ConsumerStatefulWidget {
  const _FormularioFicha({
    super.key,
    required this.ficha,
    required this.editable,
    required this.solo,
  });
  final Ficha ficha;
  final bool editable;
  final List<Widget> solo;
  @override
  ConsumerState<_FormularioFicha> createState() => _FormularioFichaState();
}

class _FormularioFichaState extends ConsumerState<_FormularioFicha> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.ficha.nombre);
  late final _apellidos = TextEditingController(text: widget.ficha.apellidos);
  late final _fecha = TextEditingController(
    text: switch (widget.ficha.fechaNacimiento) {
      final d? => _texto(d),
      null => '',
    },
  );
  late final _nivel = TextEditingController(text: widget.ficha.nivel);
  late String? _mano = widget.ficha.manoDominante;
  late String? _genero = widget.ficha.genero;
  bool _enviando = false;

  static String _texto(DateTime f) =>
      '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

  @override
  void dispose() {
    _nivel.dispose();
    _nombre.dispose();
    _apellidos.dispose();
    _fecha.dispose();
    super.dispose();
  }

  bool get _cambiado =>
      _nivel.text.trim() != (widget.ficha.nivel ?? '') ||
      _mano != widget.ficha.manoDominante ||
      _genero != widget.ficha.genero ||
      _nombre.text.trim() != widget.ficha.nombre ||
      _apellidos.text.trim() != widget.ficha.apellidos ||
      _fecha.text !=
          (widget.ficha.fechaNacimiento == null
              ? ''
              : _texto(widget.ficha.fechaNacimiento!));

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: parseFecha(_fecha.text) ?? DateTime(hoy.year - 10),
      firstDate: DateTime(hoy.year - 30),
      lastDate: hoy,
    );
    if (f != null) setState(() => _fecha.text = _texto(f));
  }

  Future<void> _actualizar() async {
    if (!_form.currentState!.validate()) return;
    final l = context.l10n;
    setState(() => _enviando = true);
    try {
      await ref
          .read(tutoresRepositoryProvider)
          .editarHijo(
            widget.ficha.jugadorId,
            _nombre.text.trim(),
            _apellidos.text.trim(),
            parseFecha(_fecha.text)!,
            genero: _genero ?? '',
            nivel: _nivel.text.trim(),
            mano: _mano ?? '',
          );
      ref.invalidate(misFichasProvider);
      ref.invalidate(nombresPorEquipoProvider);
      if (mounted) avisar(context, l.fichaActualizada);
    } catch (e) {
      if (!mounted) return;
      final t = e.toString().toLowerCase();
      avisar(
        context,
        t.contains('la cambia la escuela')
            ? l.errFechaEscuela
            : t.contains('editar_hijo')
            ? l.errMigr24
            : mensajeErrorEscuela(e),
      );
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final f = parseFecha(_fecha.text);
    final valida = f != null && !f.isAfter(DateTime.now());
    final lectura = !widget.editable;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.ficha,
            style: tema.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (_, c) {
              final dos = c.maxWidth >= 520;
              final ancho = dos ? (c.maxWidth - 16) / 2 : c.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: ancho,
                    child: TextFormField(
                      key: const Key('ficha-nombre'),
                      controller: _nombre,
                      enabled: !lectura,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.words,
                      decoration: decoracionCampo(
                        l.nombre,
                        Icons.badge_outlined,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? l.introduceNombre
                          : null,
                    ),
                  ),
                  SizedBox(
                    width: ancho,
                    child: TextFormField(
                      key: const Key('ficha-apellidos'),
                      controller: _apellidos,
                      enabled: !lectura,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.words,
                      decoration: decoracionCampo(
                        l.apellidos,
                        Icons.badge_outlined,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? l.introduceApellidos
                          : null,
                    ),
                  ),
                  SizedBox(
                    width: ancho,
                    child: TextFormField(
                      key: const Key('ficha-fecha'),
                      controller: _fecha,
                      enabled: !lectura,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      inputFormatters: [FormateadorFecha()],
                      decoration: decoracionCampo(
                        l.fechaNacimiento,
                        Icons.cake_outlined,
                        ayuda: l.formatoFecha,
                        sufijo: lectura
                            ? null
                            : IconButton(
                                tooltip: l.elegirCalendario,
                                icon: const Icon(Icons.calendar_month),
                                onPressed: _elegirFecha,
                              ),
                      ),
                      validator: (v) {
                        final d = parseFecha(v ?? '');
                        if (d == null) return l.fechaNoValida;
                        if (d.isAfter(DateTime.now())) return l.fechaFutura;
                        return null;
                      },
                    ),
                  ),
                  SizedBox(
                    width: ancho,
                    child: TextFormField(
                      key: const Key('ficha-nivel'),
                      controller: _nivel,
                      enabled: !lectura,
                      maxLength: 60,
                      onChanged: (_) => setState(() {}),
                      decoration: decoracionCampo(
                        l.nivel,
                        Icons.leaderboard_outlined,
                      ).copyWith(counterText: ''),
                    ),
                  ),
                  SizedBox(
                    width: ancho,
                    child: DropdownButtonFormField<String?>(
                      key: const Key('ficha-mano'),
                      initialValue: _mano,
                      isExpanded: true,
                      decoration: decoracionCampo(
                        l.manoDominante,
                        Icons.front_hand_outlined,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('—'),
                        ),
                        for (final m in const [
                          'DIESTRO',
                          'ZURDO',
                          'AMBIDIESTRO',
                        ])
                          DropdownMenuItem<String?>(
                            value: m,
                            child: Text(etiquetaMano(m)),
                          ),
                      ],
                      onChanged: lectura
                          ? null
                          : (v) => setState(() => _mano = v),
                    ),
                  ),
                  SizedBox(
                    width: ancho,
                    child: DropdownButtonFormField<String?>(
                      key: const Key('ficha-genero'),
                      initialValue: _genero,
                      isExpanded: true,
                      decoration: decoracionCampo(l.genero, Icons.wc_outlined),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('—'),
                        ),
                        for (final g in const ['MASCULINO', 'FEMENINO'])
                          DropdownMenuItem<String?>(
                            value: g,
                            child: Text(etiquetaGenero(g)),
                          ),
                      ],
                      onChanged: lectura
                          ? null
                          : (v) => setState(() => _genero = v),
                    ),
                  ),
                  if (valida)
                    SizedBox(
                      width: ancho,
                      height: 56,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Insignia(
                          l.categoriaX(categoriaPorEdad(f)),
                          color: cs.primary,
                          icono: Icons.emoji_events_outlined,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (widget.editable) ...[
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                key: const Key('actualizar-hijo'),
                onPressed: _enviando || !_cambiado ? null : _actualizar,
                icon: _enviando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(l.actualizar),
              ),
            ),
          ],
          if (widget.solo.isNotEmpty) ...[
            const Divider(height: 40),
            LayoutBuilder(
              builder: (_, c) {
                final dos = c.maxWidth >= 520;
                final ancho = dos ? (c.maxWidth - 24) / 2 : c.maxWidth;
                return Wrap(
                  spacing: 24,
                  children: [
                    for (final d in widget.solo)
                      SizedBox(width: ancho, child: d),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
