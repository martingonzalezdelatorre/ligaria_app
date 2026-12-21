import 'package:flutter/material.dart';
import '../../../core/theme/ligaria_theme.dart';
import '../../../core/l10n/textos.dart';
import '../../../core/routing/rutas.dart';
import '../../../core/theme/paleta.dart';
import '../../../core/theme/tipo.dart';
import '../../../core/utils/formato.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/actividad_row.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/botones.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/hoja_filtros.dart';
import '../../../core/widgets/jugador_widgets.dart';
import '../../../core/widgets/partido_widgets.dart';
import '../../../core/widgets/texto.dart';
import '../../community/application/scope.dart';
import '../../community/domain/modelos.dart';
import '../../community/presentation/acciones.dart';
import '../../notifications/presentation/notifications_page.dart';
import '../../players/presentation/perfil_secciones.dart';

/// Perfil personal. Reúne lo nuevo (actividad, partidos, amigos, preferencias) y da acceso a
/// las funciones que ya existían (grupos y ligas, Store, ranking, estadísticas, ajustes).
class MyProfilePage extends StatelessWidget {
  const MyProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.comunidad;
    final yo = s.yo;
    final l = context.legado;
    return SingleChildScrollView(
      key: const PageStorageKey('perfil'),
      child: MarcoPagina(
        max: 920,
        child: Padding(
          padding: const EdgeInsets.only(top: 40, bottom: 56),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PlayerProfileHeader(jugador: yo, esYo: true),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  PrimaryButton(texto: T.editarPerfil, icono: Icons.edit_outlined, onPressed: () => _editar(context)),
                  SecondaryButton(
                    texto: 'Mi comunidad',
                    icono: Icons.people_outline,
                    onPressed: () => context.irAPestana(3),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SeccionSobreMi(bio: yo.bio, titulo: 'Biografía'),
              const SeccionTitulo('Tu espacio'),
              _Fila(Icons.show_chart, 'Mi actividad', 'Lo último de tu comunidad', () => Rutas.abrir<void>(context, const _MiActividadPage())),
              _Fila(Icons.sports_tennis_outlined, 'Mis partidos', '${s.misPartidos.length} apuntados', () => Rutas.abrir<void>(context, const _MisPartidosPage())),
              _Fila(Icons.people_outline, 'Mis amigos', '${s.amigos.length} jugadores', () => context.irAPestana(3)),
              if (l.grupos != null) _Fila(Icons.groups_outlined, 'Mis grupos y ligas', 'Ligas, amistosos y marcador', () => l.grupos!(context)),
              if (l.estadisticas != null) _Fila(Icons.bar_chart, 'Estadísticas', 'Tu rendimiento en detalle', () => l.estadisticas!(context)),
              if (l.ranking != null) _Fila(Icons.emoji_events_outlined, 'Ranking', 'Clasificación de tus grupos', () => l.ranking!(context)),
              if (l.store != null) _Fila(Icons.storefront_outlined, 'Store', 'Tiendas y reservas de pista', () => l.store!(context)),
              _Fila(Icons.tune, 'Preferencias deportivas', _deportes(yo), () => _preferencias(context)),
              const SizedBox(height: 8),
              SeccionEstadisticas(jugador: yo),
              const SeccionTitulo('Cuenta'),
              if (l.ajustes != null) ...[
                _Fila(Icons.settings_outlined, 'Configuración', 'Cuenta, idioma y contraseña', () => l.ajustes!(context)),
                _Fila(Icons.lock_outline, 'Privacidad', 'Quién puede encontrarte', () => l.ajustes!(context)),
              ],
              _Fila(Icons.notifications_none, 'Notificaciones', s.avisosSinLeer > 0 ? '${s.avisosSinLeer} sin leer' : 'Estás al día', () => Rutas.abrir<void>(context, const NotificacionesPage())),
              if (l.mensajes != null) _Fila(Icons.forum_outlined, 'Mensajes', 'Tus conversaciones', () => l.mensajes!(context)),
              if (l.salir != null) ...[
                const SizedBox(height: 32),
                SecondaryButton(texto: 'Cerrar sesión', icono: Icons.logout, onPressed: l.salir),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _deportes(Jugador j) => j.niveles.keys.map(Formato.deporte).join(' y ');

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

/// Título de grupo dentro del perfil.
class SeccionTitulo extends StatelessWidget {
  const SeccionTitulo(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => SectionHeader(texto, padding: const EdgeInsets.only(top: 40));
}

class _Fila extends StatelessWidget {
  const _Fila(this.icono, this.titulo, this.detalle, this.onTap);
  final IconData icono;
  final String titulo, detalle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Paleta.blanco,
        borderRadius: BorderRadius.circular(16),
        boxShadow: sombraTarjeta,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Paleta.verde.withValues(alpha: .09), borderRadius: BorderRadius.circular(12)),
            child: Icon(icono, size: 22, color: Paleta.verde),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: Tipo.nombre),
                const SizedBox(height: 2),
                Text(detalle, style: Tipo.secundario),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 22, color: Paleta.grisTexto),
        ],
      ),
    ),
  );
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
