import '../../core/idioma.dart';
import 'package:flutter/material.dart';
import 'package:ligaria_ui/ligaria_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth.dart';
import '../../core/widgets.dart';
import '../../data/liga_repository.dart';
import '../../data/models.dart';
import 'escuela_providers.dart';
import 'listado_comun.dart';

/// Listado de equipos de la escuela, con el mismo diseño que el de jugadores:
/// buscador, filtro por categoría, tarjetas y paginación.
class EquiposTab extends ConsumerStatefulWidget {
  const EquiposTab({super.key, required this.escuelaId});
  final String escuelaId;

  @override
  ConsumerState<EquiposTab> createState() => _EquiposTabState();
}

class _EquiposTabState extends ConsumerState<EquiposTab> {
  /// Categoría elegida en el filtro; null = todos, '' = equipos sin categoría.
  String? _categoria;
  int _pagina = 0;
  final _busqueda = TextEditingController();

  String get escuelaId => widget.escuelaId;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  static String _categoriaDe(EquipoLite e) => e.categoria?.codigo ?? '';

  Widget _buscador() => BuscadorLista(
    claveCampo: const Key('buscar-equipo'),
    controlador: _busqueda,
    alCambiar: () => setState(() => _pagina = 0),
    alBorrar: () => setState(() {
      _busqueda.clear();
      _pagina = 0;
    }),
  );

  /// Una pastilla por cada categoría que tenga equipos, de menor a mayor edad.
  Widget _filtro(List<EquipoLite> lista, String? elegida) {
    final cuantos = <String, int>{};
    for (final c in CategoriaEquipo.values) {
      final n = lista.where((e) => _categoriaDe(e) == c.codigo).length;
      if (n > 0) cuantos[c.codigo] = n;
    }
    final sinCategoria = lista.where((e) => _categoriaDe(e).isEmpty).length;
    if (sinCategoria > 0) cuantos[''] = sinCategoria;
    Widget pastilla(String? valor, String texto, int n) => ChoiceChip(
      key: Key('filtro-equipo-${valor ?? 'todos'}'),
      label: Text('$texto ($n)'),
      selected: elegida == valor,
      onSelected: (_) => setState(() {
        _categoria = valor;
        _pagina = 0;
      }),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            pastilla(null, context.l10n.filtroTodos, lista.length),
            for (final c in cuantos.entries)
              pastilla(
                c.key,
                c.key.isEmpty
                    ? context.l10n.sinCategoria
                    : CategoriaEquipo.deCodigo(c.key)!.nombre,
                c.value,
              ),
          ],
        ),
      ),
    );
  }

  /// En el listado solo van el nombre y la categoría; el resto está en el detalle.
  Widget _tarjeta(BuildContext context, EquipoLite e) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: Key('equipo-${e.id}'),
        leading: const CircleAvatar(child: Icon(Icons.groups_outlined)),
        title: Text(e.nombre),
        subtitle: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: e.categoria == null
                ? Text(context.l10n.sinCategoria)
                : Insignia(e.categoria!.nombre, color: cs.primary),
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        // Se abre como pantalla: en tablet, navegador y escritorio dentro de la zona de contenido.
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EquipoPage(escuelaId: escuelaId, equipo: e),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final datos = ref.watch(equiposEscuelaProvider(escuelaId));
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _crear(context, ref),
        icon: const Icon(Icons.add),
        label: Text(context.l10n.nuevoEquipo),
      ),
      body: AsyncView<List<EquipoLite>>(
        value: datos,
        onRetry: () => ref.invalidate(equiposEscuelaProvider(escuelaId)),
        builder: (lista) {
          if (lista.isEmpty) {
            return EstadoVacio(
              icono: Icons.groups_outlined,
              texto: context.l10n.sinEquipos,
            );
          }
          // La búsqueda va primero: las pastillas cuentan lo que coincide.
          final hallados = lista
              .where((e) => coincideNombre(e.nombre, _busqueda.text))
              .toList();
          // Si la categoría elegida se ha quedado sin equipos, se vuelve a «Todos».
          final elegida = hallados.any((e) => _categoriaDe(e) == _categoria)
              ? _categoria
              : null;
          final visibles = [
            for (final e in hallados)
              if (elegida == null || _categoriaDe(e) == elegida) e,
          ];
          final paginas = (visibles.length / elementosPorPagina).ceil();
          // Si se ha borrado algún equipo, la página actual puede dejar de existir.
          final pagina = paginas == 0 ? 0 : _pagina.clamp(0, paginas - 1);
          final enPagina = visibles
              .skip(pagina * elementosPorPagina)
              .take(elementosPorPagina)
              .toList();
          return Column(
            children: [
              _buscador(),
              _filtro(hallados, elegida),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(equiposEscuelaProvider(escuelaId)),
                  child: hallados.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: [
                            Text(
                              context.l10n.sinCoincidenciasEquipos,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        )
                      : ListView(
                          key: ValueKey((elegida, pagina)),
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
                          children: [
                            for (final e in enPagina) _tarjeta(context, e),
                            if (paginas > 1)
                              PaginadorLista(
                                pagina: pagina,
                                paginas: paginas,
                                alElegir: (p) => setState(() => _pagina = p),
                              ),
                          ],
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _crear(BuildContext context, WidgetRef ref) async {
    final ok = await mostrarFormulario<bool>(
      context,
      (_) => _NuevoEquipoDialog(escuelaId: escuelaId),
    );
    if (ok == true) {
      ref.invalidate(equiposEscuelaProvider(escuelaId));
      if (context.mounted) avisar(context, context.l10n.equipoCreado);
    }
  }
}

class _NuevoEquipoDialog extends ConsumerStatefulWidget {
  const _NuevoEquipoDialog({required this.escuelaId});
  final String escuelaId;
  @override
  ConsumerState<_NuevoEquipoDialog> createState() => _NuevoEquipoDialogState();
}

class _NuevoEquipoDialogState extends ConsumerState<_NuevoEquipoDialog> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  String? _deporteId;
  CategoriaEquipo? _categoria;
  bool _enviando = false;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      await ref
          .read(ligaRepositoryProvider)
          .crearEquipo(
            widget.escuelaId,
            _nombre.text.trim(),
            _deporteId!,
            categoria: _categoria,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, mensajeErrorEscuela(e));
      }
    }
  }

  static IconData _icono(String nombre) {
    final n = nombre.toLowerCase();
    if (n.contains('tenis') || n.contains('pádel') || n.contains('padel')) {
      return Icons.sports_tennis;
    }
    if (n.contains('baloncesto')) return Icons.sports_basketball;
    if (n.contains('fútbol') || n.contains('futbol')) {
      return Icons.sports_soccer;
    }
    if (n.contains('balonmano')) return Icons.sports_handball;
    if (n.contains('voley')) return Icons.sports_volleyball;
    return Icons.sports;
  }

  @override
  Widget build(BuildContext context) {
    final deportes = ref.watch(deportesProvider).value ?? const <Deporte>[];
    return HojaFormulario(
      formKey: _form,
      icono: Icons.groups_rounded,
      titulo: context.l10n.nuevoEquipo,
      subtitulo: context.l10n.eligeNombreDeporte,
      etiquetaAccion: context.l10n.crearEquipo,
      iconoAccion: Icons.check_rounded,
      enviando: _enviando,
      onAccion: _guardar,
      children: [
        TextFormField(
          key: const Key('equipo-nombre'),
          controller: _nombre,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: decoracionCampo(
            context.l10n.nombreEquipo,
            Icons.shield_outlined,
            ayuda: context.l10n.ejInfantil,
          ),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? context.l10n.introduceUnNombre
              : null,
        ),
        espacioCampo,
        DropdownButtonFormField<CategoriaEquipo>(
          key: const Key('equipo-categoria'),
          initialValue: _categoria,
          isExpanded: true,
          decoration: decoracionCampo(
            context.l10n.categoriaEdad,
            Icons.cake_outlined,
          ),
          items: [
            for (final c in CategoriaEquipo.values)
              DropdownMenuItem(
                value: c,
                child: Text(
                  '${c.nombre} · ${c.rotuloAnios()}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          validator: (v) => v == null ? context.l10n.eligeCategoria : null,
          onChanged: (v) => setState(() => _categoria = v),
        ),
        espacioCampo,
        FormField<String>(
          key: const Key('equipo-deporte'),
          initialValue: _deporteId,
          validator: (v) => v == null ? context.l10n.eligeDeporte : null,
          builder: (f) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectorTarjetas<String>(
                etiqueta: context.l10n.deporte,
                valor: _deporteId,
                opciones: [
                  for (final d in deportes)
                    OpcionTarjeta(
                      d.id,
                      nombreDeporte(d.nombre),
                      _icono(d.nombre),
                    ),
                ],
                onCambio: (v) {
                  setState(() => _deporteId = v);
                  f.didChange(v);
                },
              ),
              if (f.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    f.errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Categoría para un equipo creado sin ella. Avisa, sin impedirlo, de los jugadores que no encajan.
class _CategoriaEquipoDialog extends ConsumerStatefulWidget {
  const _CategoriaEquipoDialog({required this.escuelaId, required this.equipo});
  final String escuelaId;
  final EquipoLite equipo;
  @override
  ConsumerState<_CategoriaEquipoDialog> createState() =>
      _CategoriaEquipoDialogState();
}

class _CategoriaEquipoDialogState
    extends ConsumerState<_CategoriaEquipoDialog> {
  final _form = GlobalKey<FormState>();
  CategoriaEquipo? _categoria;
  bool _enviando = false;

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      await ref
          .read(ligaRepositoryProvider)
          .asignarCategoriaEquipo(widget.equipo.id, _categoria!);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, mensajeErrorEscuela(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fuera = _fueraDeCategoria(
      ref,
      widget.escuelaId,
      widget.equipo.id,
      _categoria,
    );
    return HojaFormulario(
      formKey: _form,
      icono: Icons.cake_outlined,
      titulo: context.l10n.asignarCategoria,
      subtitulo: context.l10n.asignarCategoriaAyuda,
      etiquetaAccion: context.l10n.asignar,
      iconoAccion: Icons.check_rounded,
      enviando: _enviando,
      onAccion: _guardar,
      children: [
        DropdownButtonFormField<CategoriaEquipo>(
          key: const Key('asignar-categoria-valor'),
          initialValue: _categoria,
          isExpanded: true,
          decoration: decoracionCampo(
            context.l10n.categoriaEdad,
            Icons.cake_outlined,
          ),
          items: [
            for (final c in CategoriaEquipo.values)
              DropdownMenuItem(
                value: c,
                child: Text(
                  '${c.nombre} · ${c.rotuloAnios()}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          validator: (v) => v == null ? context.l10n.eligeCategoria : null,
          onChanged: (v) => setState(() => _categoria = v),
        ),
        if (fuera.isNotEmpty) ...[
          espacioCampo,
          Text(
            context.l10n.jugadoresFueraCategoria(fuera.join(', ')),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}

/// Nombres de los jugadores del equipo cuya edad no encaja en la categoría [cat] (aviso, no impide guardar).
List<String> _fueraDeCategoria(
  WidgetRef ref,
  String escuelaId,
  String equipoId,
  CategoriaEquipo? cat,
) {
  if (cat == null) return const [];
  final enEquipo = {
    for (final j
        in ref.watch(jugadoresEquipoEscuelaProvider(equipoId)).value ??
            const <Jugador>[])
      j.jugadorId,
  };
  final personas = ref.watch(jugadoresOrgProvider(escuelaId)).value;
  return [
    for (final p in personas ?? const <JugadorLite>[])
      if (enEquipo.contains(p.id) && !cat.admite(p.fechaNacimiento))
        p.nombreCompleto,
  ];
}

/// Edita el nombre y la categoría (años de nacimiento admitidos) de un equipo. Con el equipo inscrito
/// en una liga la categoría queda fija.
class _EditarEquipoDialog extends ConsumerStatefulWidget {
  const _EditarEquipoDialog({
    required this.escuelaId,
    required this.equipo,
    required this.enLiga,
  });
  final String escuelaId;
  final EquipoLite equipo;
  final bool enLiga;
  @override
  ConsumerState<_EditarEquipoDialog> createState() =>
      _EditarEquipoDialogState();
}

class _EditarEquipoDialogState extends ConsumerState<_EditarEquipoDialog> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.equipo.nombre);
  late CategoriaEquipo? _categoria = widget.equipo.categoria;
  bool _enviando = false;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      await ref
          .read(ligaRepositoryProvider)
          .actualizarEquipo(
            widget.equipo.id,
            _nombre.text.trim(),
            categoria: _categoria,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        avisar(context, mensajeErrorEscuela(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fuera = _fueraDeCategoria(
      ref,
      widget.escuelaId,
      widget.equipo.id,
      _categoria,
    );
    return HojaFormulario(
      formKey: _form,
      icono: Icons.edit_rounded,
      titulo: context.l10n.editarEquipo,
      subtitulo: context.l10n.editarEquipoAyuda,
      etiquetaAccion: context.l10n.guardar,
      iconoAccion: Icons.check_rounded,
      enviando: _enviando,
      onAccion: _guardar,
      children: [
        TextFormField(
          key: const Key('editar-equipo-nombre'),
          controller: _nombre,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: decoracionCampo(
            context.l10n.nombreEquipo,
            Icons.shield_outlined,
          ),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? context.l10n.introduceUnNombre
              : null,
        ),
        espacioCampo,
        DropdownButtonFormField<CategoriaEquipo>(
          key: const Key('editar-equipo-categoria'),
          initialValue: _categoria,
          isExpanded: true,
          decoration: decoracionCampo(
            context.l10n.categoriaEdad,
            Icons.cake_outlined,
          ),
          items: [
            for (final c in CategoriaEquipo.values)
              DropdownMenuItem(
                value: c,
                child: Text(
                  '${c.nombre} · ${c.rotuloAnios()}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: widget.enLiga
              ? null
              : (v) => setState(() => _categoria = v),
        ),
        if (widget.enLiga) ...[
          const SizedBox(height: 8),
          Text(
            context.l10n.categoriaBloqueadaLiga,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (fuera.isNotEmpty) ...[
          espacioCampo,
          Text(
            context.l10n.jugadoresFueraCategoria(fuera.join(', ')),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}

Future<bool> _confirmar(
  BuildContext context, {
  required Key clave,
  required String titulo,
  required String texto,
  required String accion,
}) async {
  final si = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(context.l10n.cancelar),
        ),
        FilledButton(
          key: clave,
          onPressed: () => Navigator.pop(d, true),
          child: Text(accion),
        ),
      ],
    ),
  );
  return si == true;
}

/// Detalle de un equipo: sus datos, plantilla y entrenadores. La escuela puede editarlo, eliminarlo (si no
/// está en ninguna liga) y añadir o quitar jugadores y entrenadores.
class EquipoPage extends ConsumerWidget {
  const EquipoPage({super.key, required this.escuelaId, required this.equipo});
  final String escuelaId;
  final EquipoLite equipo;

  /// La lista de la escuela manda: refleja el nombre y la categoría recién cambiados.
  EquipoLite _actual(AsyncValue<List<EquipoLite>> lista) =>
      lista.value?.where((e) => e.id == equipo.id).firstOrNull ?? equipo;

  /// ¿Tiene el equipo alguna inscripción en una liga? (el servidor lo comprueba igualmente)
  bool _enLiga(AsyncValue<List<InscripcionVista>> inscripciones) =>
      inscripciones.value?.any((i) => i.equipoId == equipo.id) ?? false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jugadores = ref.watch(jugadoresEquipoEscuelaProvider(equipo.id));
    final entrenadores = ref.watch(entrenadoresEquipoProvider(equipo.id));
    final actual = _actual(ref.watch(equiposEscuelaProvider(escuelaId)));
    final categoria = actual.categoria;
    final enLiga = _enLiga(ref.watch(inscripcionesEscuelaProvider(escuelaId)));
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(actual.nombre),
        actions: [
          IconButton(
            key: const Key('editar-equipo'),
            tooltip: l.editarEquipo,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _editar(context, ref, actual, enLiga),
          ),
          IconButton(
            key: const Key('eliminar-equipo'),
            tooltip: l.eliminarEquipo,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _eliminar(context, ref, actual, enLiga),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (categoria == null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.cake_outlined),
                title: Text(l.sinCategoria),
                subtitle: Text(l.sinCategoriaAviso),
                trailing: FilledButton.tonal(
                  key: const Key('asignar-categoria'),
                  onPressed: () => _asignarCategoria(context, ref),
                  child: Text(l.asignar),
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('anadir-jugador'),
                  onPressed: () =>
                      _anadirJugador(context, ref, actual, categoria),
                  icon: const Icon(Icons.person_add_alt),
                  label: Text(l.anadirJugador),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('asignar-entrenador'),
                  onPressed: () => _asignarEntrenador(context, ref, actual),
                  icon: const Icon(Icons.sports),
                  label: Text(l.rolEntrenador),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l.entrenadoresEquipo,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          entrenadores.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(8),
              child: Text(l.errAccion),
            ),
            data: (es) => es.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(l.sinEntrenadoresEquipo),
                  )
                : Column(
                    children: [
                      for (final u in es)
                        ListTile(
                          leading: const Icon(Icons.sports),
                          title: Text(_nombreUsuario(u)),
                          subtitle: u.nombre?.isNotEmpty == true
                              ? Text(u.email)
                              : null,
                          dense: true,
                          trailing: IconButton(
                            key: Key('quitar-entrenador-${u.usuarioId}'),
                            tooltip: l.quitar,
                            icon: const Icon(Icons.person_remove_outlined),
                            onPressed: () =>
                                _quitarEntrenador(context, ref, actual, u),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          Text(l.plantilla, style: Theme.of(context).textTheme.titleSmall),
          jugadores.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(8),
              child: Text(l.errPlantilla),
            ),
            data: (js) => js.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(l.sinJugadoresTodavia),
                  )
                : Column(
                    children: [
                      for (final j in js)
                        ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: Text(j.nombreCompleto),
                          dense: true,
                          trailing: IconButton(
                            key: Key('quitar-jugador-${j.jugadorId}'),
                            tooltip: l.quitar,
                            icon: const Icon(Icons.person_remove_outlined),
                            onPressed: () =>
                                _quitarJugador(context, ref, actual, j),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  static String _nombreUsuario(UsuarioEscuela u) =>
      u.nombre?.isNotEmpty == true ? u.nombre! : u.email;

  Future<void> _editar(
    BuildContext context,
    WidgetRef ref,
    EquipoLite actual,
    bool enLiga,
  ) async {
    final ok = await mostrarFormulario<bool>(
      context,
      (_) => _EditarEquipoDialog(
        escuelaId: escuelaId,
        equipo: actual,
        enLiga: enLiga,
      ),
    );
    if (ok == true) {
      ref.invalidate(equiposEscuelaProvider(escuelaId));
      if (context.mounted) avisar(context, context.l10n.equipoActualizado);
    }
  }

  /// Elimina el equipo tras confirmar. Un equipo inscrito en una liga no se puede eliminar.
  Future<void> _eliminar(
    BuildContext context,
    WidgetRef ref,
    EquipoLite actual,
    bool enLiga,
  ) async {
    final l = context.l10n;
    if (enLiga) {
      avisar(context, l.errEquipoEnLiga);
      return;
    }
    final si = await _confirmar(
      context,
      clave: const Key('confirmar-eliminar-equipo'),
      titulo: l.eliminarEquipo,
      texto: l.eliminarEquipoAviso(actual.nombre),
      accion: l.eliminarEquipo,
    );
    if (!si || !context.mounted) return;
    final mensajero = ScaffoldMessenger.of(context);
    final navegador = Navigator.of(context);
    try {
      await ref.read(ligaRepositoryProvider).eliminarEquipo(equipo.id);
      ref.invalidate(equiposEscuelaProvider(escuelaId));
      navegador.pop();
      mensajero.showSnackBar(SnackBar(content: Text(l.equipoEliminado)));
    } catch (e) {
      mensajero.showSnackBar(SnackBar(content: Text(mensajeErrorEscuela(e))));
    }
  }

  Future<void> _quitarJugador(
    BuildContext context,
    WidgetRef ref,
    EquipoLite actual,
    Jugador j,
  ) async {
    final l = context.l10n;
    final si = await _confirmar(
      context,
      clave: const Key('confirmar-quitar'),
      titulo: l.quitar,
      texto: l.quitarJugadorAviso(j.nombreCompleto, actual.nombre),
      accion: l.quitar,
    );
    if (!si || !context.mounted) return;
    try {
      await ref
          .read(ligaRepositoryProvider)
          .quitarJugador(equipo.id, j.jugadorId);
      ref.invalidate(jugadoresEquipoEscuelaProvider(equipo.id));
      if (context.mounted) avisar(context, l.jugadorQuitado);
    } catch (e) {
      if (context.mounted) avisar(context, mensajeErrorEscuela(e));
    }
  }

  Future<void> _quitarEntrenador(
    BuildContext context,
    WidgetRef ref,
    EquipoLite actual,
    UsuarioEscuela u,
  ) async {
    final l = context.l10n;
    final si = await _confirmar(
      context,
      clave: const Key('confirmar-quitar'),
      titulo: l.quitar,
      texto: l.quitarEntrenadorAviso(_nombreUsuario(u), actual.nombre),
      accion: l.quitar,
    );
    if (!si || !context.mounted) return;
    try {
      await ref
          .read(ligaRepositoryProvider)
          .quitarEntrenador(equipo.id, u.usuarioId);
      ref.invalidate(entrenadoresEquipoProvider(equipo.id));
      if (context.mounted) avisar(context, l.entrenadorQuitado);
    } catch (e) {
      if (context.mounted) avisar(context, mensajeErrorEscuela(e));
    }
  }

  Future<void> _asignarCategoria(BuildContext context, WidgetRef ref) async {
    final ok = await mostrarFormulario<bool>(
      context,
      (_) => _CategoriaEquipoDialog(escuelaId: escuelaId, equipo: equipo),
    );
    if (ok == true) {
      ref.invalidate(equiposEscuelaProvider(escuelaId));
      if (context.mounted) avisar(context, context.l10n.categoriaAsignada);
    }
  }

  Future<void> _anadirJugador(
    BuildContext context,
    WidgetRef ref,
    EquipoLite actual,
    CategoriaEquipo? cat,
  ) async {
    final repo = ref.read(ligaRepositoryProvider);
    try {
      final personas = await ref.read(jugadoresOrgProvider(escuelaId).future);
      final actuales = (await ref.read(
        jugadoresEquipoEscuelaProvider(equipo.id).future,
      )).map((j) => j.jugadorId).toSet();
      // Solo los jugadores cuya edad (por año de nacimiento) encaja en la categoría del equipo.
      final libres = personas
          .where(
            (p) =>
                !actuales.contains(p.id) &&
                (cat == null || cat.admite(p.fechaNacimiento)),
          )
          .toList();
      if (!context.mounted) return;
      final id = await elegirDeLista<String>(
        context,
        icono: Icons.person_add_alt_1_rounded,
        titulo: context.l10n.anadirJugador,
        subtitulo: cat == null
            ? actual.nombre
            : '${actual.nombre} · ${cat.nombre} (${cat.rotuloAnios()})',
        opciones: [
          for (final p in libres)
            (
              p.id,
              p.nombreCompleto,
              p.fechaNacimiento == null ? null : '${p.fechaNacimiento!.year}',
            ),
        ],
        vacio: cat == null || cat == CategoriaEquipo.absoluto
            ? context.l10n.noQuedanPersonas
            : context.l10n.sinJugadoresCategoria(cat.nombre),
      );
      if (id == null) return;
      await repo.anadirJugador(equipo.id, id);
      ref.invalidate(jugadoresEquipoEscuelaProvider(equipo.id));
      if (context.mounted) avisar(context, context.l10n.jugadorAnadido);
    } catch (e) {
      if (context.mounted) avisar(context, mensajeErrorEscuela(e));
    }
  }

  Future<void> _asignarEntrenador(
    BuildContext context,
    WidgetRef ref,
    EquipoLite actual,
  ) async {
    final repo = ref.read(ligaRepositoryProvider);
    try {
      final usuarios = await ref.read(
        usuariosEscuelaProvider(escuelaId).future,
      );
      // Los que ya entrenan al equipo no se vuelven a ofrecer (el servidor también lo rechaza).
      final asignados = await ref
          .read(entrenadoresEquipoProvider(equipo.id).future)
          .then(
            (es) => {for (final u in es) u.usuarioId},
            onError: (_) => <String>{},
          );
      final entrenadores = usuarios
          .where(
            (u) =>
                u.rol == rolADb(Rol.entrenador) &&
                !asignados.contains(u.usuarioId),
          )
          .toList();
      if (!context.mounted) return;
      final id = await elegirDeLista<String>(
        context,
        icono: Icons.sports,
        titulo: context.l10n.asignarEntrenador,
        subtitulo: actual.nombre,
        opciones: [
          for (final u in entrenadores) (u.usuarioId, _nombreUsuario(u), null),
        ],
        vacio: context.l10n.sinEntrenadores,
      );
      if (id == null) return;
      await repo.asignarEntrenador(equipo.id, id);
      ref.invalidate(entrenadoresEquipoProvider(equipo.id));
      if (context.mounted) avisar(context, context.l10n.entrenadorAsignado);
    } catch (e) {
      if (context.mounted) avisar(context, mensajeErrorEscuela(e));
    }
  }
}
