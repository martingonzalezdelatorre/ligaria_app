import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/idioma.dart';
import '../../data/liga_repository.dart';
import '../../data/models.dart';

/// Convocatorias de un partido. Si no se pueden leer, la sección no se muestra.
final convocatoriasProvider = FutureProvider.autoDispose
    .family<List<Convocatoria>, String>((ref, encuentroId) async {
      try {
        return await ref
            .watch(ligaRepositoryProvider)
            .convocatorias(encuentroId: encuentroId);
      } catch (_) {
        return const [];
      }
    });

/// Partidos con alguna convocatoria que tengo que confirmar.
final partidosPorConfirmarProvider = FutureProvider<Set<String>>((ref) async {
  try {
    final l = await ref.watch(ligaRepositoryProvider).convocatorias();
    return {
      for (final c in l)
        if (c.pendiente) c.encuentroId,
    };
  } catch (_) {
    return const {};
  }
});

/// Todas las convocatorias a las que puedo responder (yo o mis hijos), de cualquier partido.
final misConvocatoriasProvider = FutureProvider<List<Convocatoria>>(
  (ref) => ref.watch(ligaRepositoryProvider).convocatorias(),
);

void _refrescar(WidgetRef ref, String encuentroId) {
  ref.invalidate(convocatoriasProvider(encuentroId));
  ref.invalidate(partidosPorConfirmarProvider);
  ref.invalidate(misConvocatoriasProvider);
}

/// Responde a una convocatoria (aprobarla o decir que no puede ir) y avisa del resultado.
Future<void> responderConvocatoria(
  BuildContext context,
  WidgetRef ref,
  Convocatoria c,
  bool asiste,
) => _enviar(
  context,
  ref,
  c.encuentroId,
  (r) => r.responderConvocatoria(c.encuentroId, c.jugadorId, asiste),
  context.l10n.respuestaGuardada,
);

Future<void> _enviar(
  BuildContext context,
  WidgetRef ref,
  String encuentroId,
  Future<void> Function(LigaRepository) accion,
  String hecho,
) async {
  final error = context.l10n.errConvocatoria;
  final cerrado = context.l10n.errConvocatoriaCerrada;
  try {
    await accion(ref.read(ligaRepositoryProvider));
    _refrescar(ref, encuentroId);
    if (context.mounted) avisar(context, hecho);
  } catch (e) {
    if (context.mounted) {
      avisar(context, e.toString().contains('ya no admite') ? cerrado : error);
    }
  }
}

String _respuesta(BuildContext context, bool? asiste) => switch (asiste) {
  true => context.l10n.asistira,
  false => context.l10n.noAsistira,
  null => context.l10n.sinResponder,
};

/// En el detalle de un partido pendiente: la familia apunta a sus hijos o confirma la convocatoria,
/// y quien entrena el equipo marca a los convocados y ve las respuestas.
class SeccionConvocatoria extends ConsumerWidget {
  const SeccionConvocatoria({super.key, required this.encuentroId});
  final String encuentroId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(convocatoriasProvider(encuentroId)).value;
    if (lista == null || lista.isEmpty) return const SizedBox.shrink();
    final mios = lista.where((c) => c.esMio).toList();
    final equipos = <String, List<Convocatoria>>{};
    for (final c in lista.where((c) => c.gestiona)) {
      (equipos[c.equipoId] ??= []).add(c);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Text(
          context.l10n.convocatoria,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        for (final c in mios) _MiRespuesta(c),
        for (final e in equipos.entries)
          _Convocados(key: ValueKey(e.key), jugadores: e.value),
      ],
    );
  }
}

class _MiRespuesta extends ConsumerWidget {
  const _MiRespuesta(this.c);
  final Convocatoria c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final tema = Theme.of(context);
    Widget boton(bool asiste, String texto) {
      void pulsar() => _enviar(
        context,
        ref,
        c.encuentroId,
        (r) => r.responderConvocatoria(c.encuentroId, c.jugadorId, asiste),
        l.respuestaGuardada,
      );
      final clave = Key('${asiste ? 'asiste' : 'no-asiste'}-${c.jugadorId}');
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
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.nombre, style: tema.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              c.convocado
                  ? (c.asiste == null
                        ? l.convocadoPorConfirmar
                        : '${l.convocado} · ${_respuesta(context, c.asiste)}')
                  : _respuesta(context, c.asiste),
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            if (c.puedeResponder)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  boton(
                    true,
                    c.convocado ? l.aprobarConvocatoria : l.apuntarPartido,
                  ),
                  boton(false, l.noPuedeIr),
                ],
              )
            else
              Text(l.respondeTutor, style: tema.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Convocados extends ConsumerStatefulWidget {
  const _Convocados({super.key, required this.jugadores});
  final List<Convocatoria> jugadores;
  @override
  ConsumerState<_Convocados> createState() => _ConvocadosState();
}

class _ConvocadosState extends ConsumerState<_Convocados> {
  /// Cambios sin guardar sobre lo que hay en el servidor.
  final Map<String, bool> _cambios = {};

  bool _marcado(Convocatoria c) => _cambios[c.jugadorId] ?? c.convocado;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final primero = widget.jugadores.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              title: Text(primero.equipo),
              subtitle: Text(l.marcaConvocados),
            ),
            for (final c in widget.jugadores)
              CheckboxListTile(
                key: Key('convocar-${c.jugadorId}'),
                title: Text(c.nombre),
                subtitle: Text(_respuesta(context, c.asiste)),
                value: _marcado(c),
                onChanged: (v) =>
                    setState(() => _cambios[c.jugadorId] = v ?? false),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: FilledButton(
                key: Key('guardar-convocatoria-${primero.equipoId}'),
                onPressed: () => _enviar(
                  context,
                  ref,
                  primero.encuentroId,
                  (r) => r.convocar(primero.encuentroId, primero.equipoId, [
                    for (final c in widget.jugadores)
                      if (_marcado(c)) c.jugadorId,
                  ]),
                  l.convocatoriaGuardada,
                ),
                child: Text(l.guardarConvocatoria),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
