import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../core/auth.dart';
import '../../data/derechos_repository.dart';
import '../../data/tutores_repository.dart';
import 'alumno_providers.dart';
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
          : _contenido(context, ref, f),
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
                      onPressed: _ocupado ? null : () => _cambiar(true),
                      child: Text(l.darConsentimiento),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
