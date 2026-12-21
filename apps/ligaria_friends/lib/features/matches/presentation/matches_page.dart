import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/botones.dart';
import '../../../core/widgets/entradas.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/hoja_filtros.dart';
import '../../../core/widgets/partido_widgets.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/comunidad_store.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import 'create_match_page.dart';

const _fechas = {
  Fecha.hoy: 'Hoy',
  Fecha.manana: 'Mañana',
  Fecha.finDeSemana: 'Fin de semana',
  Fecha.semana: 'Esta semana',
};

const _niveles = {
  NivelBanda.iniciacion: 'Iniciación',
  NivelBanda.intermedio: 'Intermedio',
  NivelBanda.avanzado: 'Avanzado',
};

/// Hay partido: descubrimiento de partidos con filtros y acceso visible a «Crear partido».
class MatchesPage extends StatelessWidget {
  const MatchesPage({super.key});

  void _crear(BuildContext c) => Rutas.abrir<void>(c, const CreateMatchPage());

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final f = s.filtrosPartidos;
    final lista = s.partidosFiltrados;
    return SingleChildScrollView(
      key: const PageStorageKey('partidos'),
      child: MarcoPagina(
        child: LayoutBuilder(
          builder: (context, c) {
            final dos = c.maxWidth >= 900;
            final izquierda = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilterChipRow(
                  children: [
                    LgFilterChip(
                      texto: T.tenis,
                      seleccionado: f.deporte == Disciplina.tenis,
                      onTap: () => s.filtrarPartidos(f.copyWith(deporte: f.deporte == Disciplina.tenis ? null : Disciplina.tenis)),
                    ),
                    LgFilterChip(
                      texto: T.padel,
                      seleccionado: f.deporte == Disciplina.padel,
                      onTap: () => s.filtrarPartidos(f.copyWith(deporte: f.deporte == Disciplina.padel ? null : Disciplina.padel)),
                    ),
                    LgFilterChip(
                      texto: T.pickleball,
                      seleccionado: f.deporte == Disciplina.pickleball,
                      onTap: () => s.filtrarPartidos(f.copyWith(deporte: f.deporte == Disciplina.pickleball ? null : Disciplina.pickleball)),
                    ),
                    LgFilterChip(
                      texto: f.fecha == Fecha.cualquiera ? T.fecha : _fechas[f.fecha]!,
                      icono: Icons.calendar_today_outlined,
                      desplegable: true,
                      seleccionado: f.fecha != Fecha.cualquiera,
                      onTap: () => _hoja(context, s),
                    ),
                    LgFilterChip(
                      texto: f.localidad ?? T.ubicacion,
                      icono: Icons.place_outlined,
                      desplegable: true,
                      seleccionado: f.localidad != null,
                      onTap: () => _hoja(context, s),
                    ),
                    LgFilterChip(
                      texto: f.nivel == NivelBanda.cualquiera ? T.nivel : _niveles[f.nivel]!,
                      desplegable: true,
                      seleccionado: f.nivel != NivelBanda.cualquiera,
                      onTap: () => _hoja(context, s),
                    ),
                    LgFilterChip(
                      texto: T.plazasDisponibles,
                      seleccionado: f.soloConPlazas,
                      onTap: () => s.filtrarPartidos(f.copyWith(soloConPlazas: !f.soloConPlazas)),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(lista.length == 1 ? '1 partido' : '${lista.length} partidos', style: Tipo.secundario),
                    ),
                    if (f.activos > 0)
                      InlineAction(texto: T.limpiar, onTap: () => s.filtrarPartidos(const FiltrosPartidos())),
                  ],
                ),
                const Divider(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: lista.isEmpty
                      ? EmptyState(
                          key: const ValueKey('vacio'),
                          titulo: 'No hay partidos con esos filtros.',
                          texto: 'Amplía la búsqueda o crea tú el partido y deja que se apunte la gente.',
                          icono: Icons.event_busy_outlined,
                          accion: T.crearPartido,
                          onAccion: () => _crear(context),
                        )
                      : Column(
                          key: ValueKey('l${lista.length}${f.activos}'),
                          children: [
                            for (final p in lista)
                              MatchRow(
                                partido: p,
                                inscrito: s.inscrito(p),
                                onTap: () => Acciones.verPartido(context, p.id),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: 48),
              ],
            );
            return Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Expanded(
                        child: EditorialTitle(T.partidosTitulo, enfasis: 'partido.', sobretitulo: 'Partidos', tam: 52),
                      ),
                      if (!dos) PrimaryButton(texto: 'Crear', icono: Icons.add, acento: true, compacto: true, onPressed: () => _crear(context)),
                    ],
                  ),
                  const SizedBox(height: 28),
                  if (dos)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 7, child: izquierda),
                        const SizedBox(width: 56),
                        Expanded(flex: 4, child: _Lateral(onCrear: () => _crear(context))),
                      ],
                    )
                  else
                    izquierda,
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Panel único con fecha, ubicación y nivel.
  Future<void> _hoja(BuildContext context, ComunidadStore s) {
    var b = s.filtrosPartidos;
    return mostrarHojaFiltros<void>(
      context,
      builder: (_) => StatefulBuilder(
        builder: (sheet, setState) => FilterBottomSheet(
          titulo: T.filtros,
          onLimpiar: () => setState(() => b = const FiltrosPartidos()),
          onAplicar: () {
            s.filtrarPartidos(b);
            Navigator.of(sheet).pop();
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OptionGroup<Fecha>(
                titulo: T.fecha,
                opciones: _fechas,
                seleccionadas: {if (b.fecha != Fecha.cualquiera) b.fecha},
                onToggle: (v) => setState(() => b = b.copyWith(fecha: b.fecha == v ? Fecha.cualquiera : v)),
              ),
              OptionGroup<String>(
                titulo: T.ubicacion,
                opciones: {for (final l in s.localidadesPartidos) l: l},
                seleccionadas: {?b.localidad},
                onToggle: (v) => setState(() => b = b.copyWith(localidad: b.localidad == v ? null : v)),
              ),
              OptionGroup<NivelBanda>(
                titulo: T.nivel,
                opciones: _niveles,
                seleccionadas: {if (b.nivel != NivelBanda.cualquiera) b.nivel},
                onToggle: (v) => setState(() => b = b.copyWith(nivel: b.nivel == v ? NivelBanda.cualquiera : v)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Columna lateral en pantallas anchas: invitación a crear y tus próximos partidos.
class _Lateral extends StatelessWidget {
  const _Lateral({required this.onCrear});
  final VoidCallback onCrear;

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final mios = s.misPartidos.where((p) => !p.cancelado).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(28),
          decoration: const BoxDecoration(color: Paleta.verde),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('¿No encuentras hueco?', style: Tipo.titulo(28, color: Paleta.crema)),
              const SizedBox(height: 10),
              Text(
                'Publica tu partido en menos de un minuto y deja que tu comunidad se apunte.',
                style: Tipo.cuerpo.copyWith(color: Paleta.linea),
              ),
              const SizedBox(height: 20),
              PrimaryButton(texto: T.crearPartido, icono: Icons.add, acento: true, onPressed: onCrear),
            ],
          ),
        ),
        SectionHeader('Tus próximos partidos', padding: const EdgeInsets.only(top: 32)),
        if (mios.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text('Aún no te has apuntado a ningún partido.', style: Tipo.secundario),
          )
        else
          for (final p in mios)
            MatchRow(partido: p, compacta: true, inscrito: true, onTap: () => Acciones.verPartido(context, p.id)),
      ],
    );
  }
}
