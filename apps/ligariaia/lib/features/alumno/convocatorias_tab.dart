import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/idioma.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../calendario/calendario.dart';
import '../partido/convocatoria.dart';
import '../partido/detalle_partido_page.dart';

/// Pestaña «Convocatorias» de la familia: todas las convocatorias de mis hijos en un solo sitio,
/// las pendientes primero, para aprobarlas (o decir que no pueden ir) sin abrir cada partido.
class ConvocatoriasTab extends ConsumerWidget {
  const ConvocatoriasTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    // El calendario ya trae los partidos de mis equipos: de ahí salen rival, fecha y lugar.
    final partidos = {
      for (final i
          in ref.watch(agendaProvider(false)).value ?? const <ItemAgenda>[])
        if (i.encuentro != null) i.encuentro!.id: i.encuentro!,
    };
    return AsyncView<List<Convocatoria>>(
      value: ref.watch(misConvocatoriasProvider),
      onRetry: () => ref.invalidate(misConvocatoriasProvider),
      builder: (todas) {
        final lista =
            todas.where((c) => c.puedeResponder && c.convocado).toList()
              ..sort((a, b) {
                final fa = partidos[a.encuentroId]?.fecha;
                final fb = partidos[b.encuentroId]?.fecha;
                if (fa == null || fb == null)
                  return fa == null ? (fb == null ? 0 : 1) : -1;
                return fa.compareTo(fb);
              });
        final pendientes = lista.where((c) => c.asiste == null).toList();
        final respondidas = lista.where((c) => c.asiste != null).toList();
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(misConvocatoriasProvider);
            ref.invalidate(agendaProvider);
            await ref.read(misConvocatoriasProvider.future);
          },
          child: lista.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 80),
                    EstadoVacio(
                      icono: Icons.how_to_reg_outlined,
                      texto: l.sinConvocatorias,
                    ),
                  ],
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 100),
                  children: [
                    ContenidoCentrado(
                      maxAncho: 1100,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (pendientes.isNotEmpty)
                              _Grupo(
                                l.convPendientes,
                                pendientes,
                                partidos,
                                true,
                              ),
                            if (respondidas.isNotEmpty)
                              _Grupo(
                                l.convRespondidas,
                                respondidas,
                                partidos,
                                false,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo(this.titulo, this.items, this.partidos, this.pendiente);
  final String titulo;
  final List<Convocatoria> items;
  final Map<String, EncuentroVista> partidos;
  final bool pendiente;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Row(
            children: [
              Text(
                titulo,
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Insignia(
                '${items.length}',
                color: pendiente
                    ? tema.colorScheme.error
                    : tema.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (_, c) {
            final dos = c.maxWidth >= 720;
            final ancho = dos ? (c.maxWidth - 12) / 2 : c.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final x in items)
                  SizedBox(
                    width: ancho,
                    child: _TarjetaConvocatoria(
                      key: ValueKey('${x.encuentroId}|${x.jugadorId}'),
                      c: x,
                      partido: partidos[x.encuentroId],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TarjetaConvocatoria extends ConsumerWidget {
  const _TarjetaConvocatoria({super.key, required this.c, this.partido});
  final Convocatoria c;
  final EncuentroVista? partido;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final p = partido;
    final lugar = [?p?.sede, ?p?.pista].join(' · ');
    Widget boton(bool asiste, String texto) {
      void pulsar() => responderConvocatoria(context, ref, c, asiste);
      final clave = Key(
        'conv-${asiste ? 'asiste' : 'no-asiste'}-${c.jugadorId}-${c.encuentroId}',
      );
      return c.asiste == asiste
          ? FilledButton.icon(
              key: clave,
              onPressed: pulsar,
              icon: const Icon(Icons.check_rounded),
              label: Text(texto),
            )
          : OutlinedButton(key: clave, onPressed: pulsar, child: Text(texto));
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                Insignia(c.nombre, color: cs.tertiary, icono: Icons.child_care),
                Insignia(
                  c.asiste == null
                      ? l.sinResponder
                      : (c.asiste! ? l.asistira : l.noAsistira),
                  color: c.asiste == null
                      ? cs.error
                      : (c.asiste! ? cs.primary : cs.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              p == null ? c.equipo : '${p.local} – ${p.visitante}',
              style: tema.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (p?.fecha != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${fechaLarga(p!.fecha!)}${p.conHora ? ' · ${horaCorta(p.fecha!)}' : ''}',
                  style: tema.textTheme.bodyMedium,
                ),
              ),
            if (lugar.isNotEmpty)
              Text(
                lugar,
                style: tema.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                boton(
                  true,
                  c.asiste == null ? l.aprobarConvocatoria : l.asistira,
                ),
                boton(false, l.noPuedeIr),
                if (p != null)
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DetallePartidoPage(encuentro: p),
                      ),
                    ),
                    child: Text(l.convVerPartido),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
