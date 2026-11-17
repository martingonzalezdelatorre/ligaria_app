import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth.dart';
import '../inscripcion/inscripcion_tab.dart';
import 'ficha_tab.dart';
import 'liga_tab.dart';

/// Área alumno/familia: Liga (selector de mis ligas, mi equipo, calendario, resultados, clasificación), Mi ficha
/// y, para los tutores de una escuela, la inscripción de menores.
class AlumnoHome extends ConsumerWidget {
  const AlumnoHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esTutor = (ref.watch(pertenenciasProvider).value ?? const <Pertenencia>[]).any((p) => p.rol == Rol.tutor && p.orgTipo == 'ESCUELA');
    return AreaTabs(secciones: [
      const SeccionArea(Icons.emoji_events_outlined, 'Liga', LigaTab(), iconoActivo: Icons.emoji_events),
      const SeccionArea(Icons.badge_outlined, 'Mi ficha', FichaTab(), iconoActivo: Icons.badge),
      if (esTutor) const SeccionArea(Icons.assignment_outlined, 'Inscripción', InscripcionTab(), iconoActivo: Icons.assignment),
    ]);
  }
}
