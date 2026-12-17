import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import '../../core/idioma.dart';
import '../../core/widgets.dart';
import '../../data/categoria_edad.dart';
import '../../data/models.dart';
import '../../data/tutores_repository.dart';
import 'escuela_providers.dart';

/// Detalle de un jugador para pantallas que no son de móvil (tablet, navegador, escritorio).
///
/// En vez de la lista apilada del móvil, separa la ficha del jugador (a la izquierda) de sus tutores
/// (a la derecha), con las acciones a la vista en lugar de escondidas en un menú.
class JugadorDetalleAncho extends StatelessWidget {
  const JugadorDetalleAncho({
    super.key,
    required this.jugador,
    required this.tutores,
    required this.maxTutores,
    required this.sinConsentimiento,
    required this.onAnadirTutor,
    required this.onReenviar,
    required this.onEditarTutor,
    required this.onInvitarAlumno,
  });
  final JugadorLite jugador;
  final List<TutorJugador> tutores;
  final int maxTutores;
  final bool sinConsentimiento;
  final VoidCallback onAnadirTutor, onInvitarAlumno;
  final ValueChanged<List<TutorJugador>> onReenviar;
  final ValueChanged<TutorJugador> onEditarTutor;

  @override
  Widget build(BuildContext context) {
    final dosColumnas = MediaQuery.sizeOf(context).width >= Pantalla.media;
    final ficha = _FichaJugador(
      jugador: jugador,
      sinConsentimiento: sinConsentimiento,
      hayPendientes: tutores.any((t) => t.pendiente),
      onInvitarAlumno: onInvitarAlumno,
      onReenviar: () => onReenviar(tutores),
    );
    final seccionTutores = _SeccionTutores(
      tutores: tutores,
      maxTutores: maxTutores,
      onAnadir: onAnadirTutor,
      onReenviar: (t) => onReenviar([t]),
      onEditar: onEditarTutor,
    );
    return SingleChildScrollView(
      child: ContenidoCentrado(
        maxAncho: 1280,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
          child: dosColumnas
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 320, child: ficha),
                    const SizedBox(width: 28),
                    Expanded(child: seccionTutores),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [ficha, const SizedBox(height: 28), seccionTutores],
                ),
        ),
      ),
    );
  }
}

String _iniciales(String nombre) {
  final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final letras = [for (final p in partes.take(2)) p[0].toUpperCase()];
  return letras.isEmpty ? '?' : letras.join();
}

/// Línea de dato con icono (selectable para poder copiar correos y teléfonos).
class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.texto);
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 19, color: cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: SelectableText(
              texto,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _FichaJugador extends StatelessWidget {
  const _FichaJugador({
    required this.jugador,
    required this.sinConsentimiento,
    required this.hayPendientes,
    required this.onInvitarAlumno,
    required this.onReenviar,
  });
  final JugadorLite jugador;
  final bool sinConsentimiento, hayPendientes;
  final VoidCallback onInvitarAlumno, onReenviar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final nac = jugador.fechaNacimiento;
    const alto = Size.fromHeight(48);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: cs.primaryContainer,
                  child: Text(
                    _iniciales(jugador.nombreCompleto),
                    style: t.textTheme.titleLarge?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    jugador.nombreCompleto,
                    style: t.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (nac != null) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Insignia(categoriaPorEdad(nac), color: cs.primary),
                  if (sinConsentimiento)
                    Insignia(
                      context.l10n.consentSinConsentimiento,
                      color: cs.error,
                      icono: Icons.gpp_maybe_outlined,
                    ),
                ],
              ),
            ],
            const Divider(height: 32),
            _Dato(
              Icons.cake_outlined,
              nac == null
                  ? context.l10n.sinFechaNac
                  : context.l10n.edadYFecha(edadDe(nac), fechaLarga(nac)),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                key: const Key('invitar-alumno-detalle'),
                style: FilledButton.styleFrom(minimumSize: alto),
                onPressed: onInvitarAlumno,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: Text(context.l10n.invitarAlumno),
              ),
            ),
            if (hayPendientes) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('reenviar-todas-detalle'),
                  style: OutlinedButton.styleFrom(minimumSize: alto),
                  onPressed: onReenviar,
                  icon: const Icon(Icons.send_outlined),
                  label: Text(context.l10n.reenviarInvitacion),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SeccionTutores extends StatelessWidget {
  const _SeccionTutores({
    required this.tutores,
    required this.maxTutores,
    required this.onAnadir,
    required this.onReenviar,
    required this.onEditar,
  });
  final List<TutorJugador> tutores;
  final int maxTutores;
  final VoidCallback onAnadir;
  final ValueChanged<TutorJugador> onReenviar, onEditar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      context.l10n.tituloTutores,
                      style: t.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Insignia('${tutores.length}/$maxTutores', color: cs.primary),
                ],
              ),
            ),
            if (tutores.length < maxTutores) ...[
              const SizedBox(width: 12),
              FilledButton.icon(
                key: const Key('anadir-tutor-detalle'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                ),
                onPressed: onAnadir,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(
                  tutores.isEmpty
                      ? context.l10n.anadirTutor
                      : context.l10n.anadirSegundoTutor,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        if (tutores.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  Icon(
                    Icons.family_restroom_outlined,
                    size: 30,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      context.l10n.sinTutor,
                      style: t.textTheme.bodyLarge?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, caja) {
              // Dos tarjetas por fila solo si caben con holgura (si no, el correo y los botones se parten).
              final dos = caja.maxWidth >= 720;
              final ancho = dos ? (caja.maxWidth - 16) / 2 : caja.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final x in tutores)
                    SizedBox(
                      width: ancho,
                      child: _TutorTarjeta(
                        tutor: x,
                        onReenviar: () => onReenviar(x),
                        onEditar: () => onEditar(x),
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

class _TutorTarjeta extends StatelessWidget {
  const _TutorTarjeta({
    required this.tutor,
    required this.onReenviar,
    required this.onEditar,
  });
  final TutorJugador tutor;
  final VoidCallback onReenviar, onEditar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final x = tutor;
    final correo = x.email.isNotEmpty && x.email != x.nombre ? x.email : null;
    final telefono = (x.telefono ?? '').isEmpty ? null : x.telefono!;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: cs.primaryContainer,
                  child: Text(
                    _iniciales(x.nombre),
                    style: t.textTheme.titleSmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        x.nombre,
                        style: t.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (x.parentesco != null)
                        Text(
                          etiquetaParentesco(context.l10n, x.parentesco),
                          style: t.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (x.pendiente) ...[
                  const SizedBox(width: 8),
                  Insignia(
                    context.l10n.pendiente,
                    color: cs.tertiary,
                    icono: Icons.schedule,
                  ),
                ],
              ],
            ),
            if (correo != null || telefono != null) ...[
              const SizedBox(height: 14),
              if (correo != null) _Dato(Icons.mail_outline, correo),
              if (telefono != null) _Dato(Icons.phone_outlined, telefono),
            ],
            if (x.pendiente) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      key: Key('reenviar-${x.email}'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: onReenviar,
                      icon: const Icon(Icons.send_outlined, size: 18),
                      label: Text(context.l10n.reenviar),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: Key('editar-${x.email}'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: onEditar,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(context.l10n.editar),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
