import 'package:flutter/material.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/actividad_row.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/hoja_filtros.dart';
import '../../../core/widgets/partido_widgets.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import '../../shell/marco_escritorio.dart';
import 'perfil_ancho.dart';

/// Perfil personal. Reúne lo nuevo (actividad, partidos, amigos, preferencias) y da acceso a
/// las funciones que ya existían (grupos y ligas, Store, ranking, estadísticas, ajustes).
class MyProfilePage extends StatelessWidget {
  const MyProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return PerfilAncho(
      onEditar: () => _editar(context),
      onPreferencias: () => _preferencias(context),
      onActividad: () => Rutas.abrir<void>(context, const _MiActividadPage(), destino: Destino.perfil),
      onPartidos: () => Rutas.abrir<void>(context, const _MisPartidosPage(), destino: Destino.perfil),
    );
  }

  Future<void> _editar(BuildContext context) {
    final store = context.comunidadAccion;
    final nombre = TextEditingController(text: store.yo.nombre);
    final loc = TextEditingController(text: store.yo.localidad);
    final bio = TextEditingController(text: store.yo.bio);
    final messenger = ScaffoldMessenger.of(context);
    return mostrarHojaFiltros<void>(
      context,
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: FilterBottomSheet(
          titulo: T.editarPerfil,
          textoAplicar: 'Guardar',
          onLimpiar: () {
            nombre.text = store.yo.nombre;
            loc.text = store.yo.localidad;
            bio.text = store.yo.bio;
          },
          onAplicar: () {
            if (nombre.text.trim().isEmpty) return;
            store.editarPerfil(nombre: nombre.text.trim(), localidad: loc.text.trim(), bio: bio.text.trim());
            Navigator.of(sheet).pop();
            messenger.showSnackBar(const SnackBar(content: Text('Perfil actualizado.')));
          },
          child: Column(
            children: [
              const SizedBox(height: 12),
              TextField(controller: nombre, decoration: const InputDecoration(labelText: 'Nombre')),
              const SizedBox(height: 12),
              TextField(controller: loc, decoration: const InputDecoration(labelText: 'Localidad')),
              const SizedBox(height: 12),
              TextField(controller: bio, maxLines: 4, maxLength: 240, decoration: const InputDecoration(labelText: 'Sobre mí')),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      nombre.dispose();
      loc.dispose();
      bio.dispose();
    });
  }

  Future<void> _preferencias(BuildContext context) {
    final store = context.comunidadAccion;
    var sel = {...store.yo.niveles.keys};
    return mostrarHojaFiltros<void>(
      context,
      builder: (_) => StatefulBuilder(
        builder: (sheet, setState) => FilterBottomSheet(
          titulo: 'Preferencias deportivas',
          textoAplicar: 'Guardar',
          onLimpiar: () => setState(() => sel = {...Disciplina.values}),
          onAplicar: () {
            if (sel.isEmpty) {
              mostrarAviso(sheet, 'Elige al menos un deporte.');
              return;
            }
            store.editarPerfil(deportes: sel);
            Navigator.of(sheet).pop();
          },
          child: OptionGroup<Disciplina>(
            titulo: 'Deportes que practicas',
            opciones: const {Disciplina.tenis: T.tenis, Disciplina.padel: T.padel, Disciplina.pickleball: T.pickleball},
            seleccionadas: sel,
            onToggle: (d) => setState(() => sel = sel.contains(d) ? ({...sel}..remove(d)) : {...sel, d}),
          ),
        ),
      ),
    );
  }
}

class _SubPagina extends StatelessWidget {
  const _SubPagina({required this.titulo, required this.enfasis, required this.hijos});
  final String titulo, enfasis;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Volver',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    ),
    body: SingleChildScrollView(
      child: MarcoPagina(
        max: 760,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [EditorialTitle(titulo, enfasis: enfasis, tam: 48), const SizedBox(height: 24), const Divider(), ...hijos],
          ),
        ),
      ),
    ),
  );
}

class _MiActividadPage extends StatelessWidget {
  const _MiActividadPage();

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    return _SubPagina(
      titulo: 'Mi actividad.',
      enfasis: 'actividad.',
      hijos: [
        for (final a in s.actividad)
          if (s.jugador(a.jugadorId) case final j?)
            ActivityRow(
              actividad: a,
              jugador: j,
              onTap: () => a.partidoId != null ? Acciones.verPartido(context, a.partidoId!) : Acciones.verPerfil(context, j.id),
            ),
      ],
    );
  }
}

class _MisPartidosPage extends StatelessWidget {
  const _MisPartidosPage();

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final lista = s.misPartidos;
    return _SubPagina(
      titulo: 'Mis partidos.',
      enfasis: 'partidos.',
      hijos: [
        if (lista.isEmpty)
          EmptyState(
            titulo: 'Aún no tienes partidos.',
            texto: 'Apúntate a uno o publica el tuyo.',
            icono: Icons.event_outlined,
            accion: 'Ver partidos',
            onAccion: () => context.irAPestana(2),
          )
        else
          for (final p in lista) MatchRow(partido: p, inscrito: true, onTap: () => Acciones.verPartido(context, p.id)),
      ],
    );
  }
}
