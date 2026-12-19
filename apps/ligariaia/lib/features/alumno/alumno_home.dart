import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../calendario/calendario.dart';
import 'aviso_firmas.dart';
import 'convocatorias_tab.dart';
import 'ficha_tab.dart';
import 'liga_tab.dart';

/// Área alumno/familia: Liga (selector de mis ligas, mi equipo, calendario, resultados, clasificación) y Mi ficha.
class AlumnoHome extends ConsumerWidget {
  const AlumnoHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AvisoFirmas(
    child: AreaTabs(
      secciones: [
        SeccionArea(
          Icons.emoji_events_outlined,
          context.l10n.secLiga,
          const LigaTab(),
          iconoActivo: Icons.emoji_events,
        ),
        SeccionArea(
          Icons.calendar_month_outlined,
          context.l10n.secCalendario,
          const CalendarioTab(),
          iconoActivo: Icons.calendar_month,
        ),
        SeccionArea(
          Icons.how_to_reg_outlined,
          context.l10n.secConvocatorias,
          const ConvocatoriasTab(),
          iconoActivo: Icons.how_to_reg,
        ),
        SeccionArea(
          Icons.badge_outlined,
          context.l10n.miFicha,
          const FichaTab(),
          iconoActivo: Icons.badge,
        ),
      ],
    ),
  );
}
