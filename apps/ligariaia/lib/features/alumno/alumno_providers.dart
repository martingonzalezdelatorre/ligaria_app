import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/liga_repository.dart';
import '../../data/models.dart';

final misLigasProvider = FutureProvider<List<Liga>>(
  (ref) => ref.watch(ligaRepositoryProvider).misLigas(),
);
final misEquiposProvider = FutureProvider<List<MiEquipo>>(
  (ref) => ref.watch(ligaRepositoryProvider).misEquipos(),
);

/// Mis equipos según el área: en la del entrenador, los que entreno; en la de familia y alumno,
/// aquellos en que juego yo o mis hijos.
/// Es una función y no un provider derivado para respetar los `ProviderScope` que sustituyen
/// [misEquiposProvider] (la vista de las ligas en que participa una escuela).
AsyncValue<List<MiEquipo>> equiposDeArea(WidgetRef ref, bool soloEntrenador) {
  // Un entrenador puede llevar varios equipos: si ha elegido uno, calendario, resultados,
  // clasificación y entrenos se limitan a él (null = todos).
  final activo = soloEntrenador
      ? ref.watch(equipoActivoEntrenadorProvider)
      : null;
  return ref.watch(misEquiposProvider).whenData((l) {
    final area = l
        .where((e) => (e.rol == 'entrenador') == soloEntrenador)
        .toList();
    if (activo == null || !area.any((e) => e.equipoId == activo)) return area;
    return area.where((e) => e.equipoId == activo).toList();
  });
}

/// Equipo que el entrenador tiene seleccionado en su área; null = todos sus equipos.
class EquipoActivoEntrenador extends Notifier<String?> {
  @override
  String? build() => null;
  void elegir(String? equipoId) => state = equipoId;
}

final equipoActivoEntrenadorProvider =
    NotifierProvider<EquipoActivoEntrenador, String?>(
      EquipoActivoEntrenador.new,
    );

/// Nombres de mis hijos (y el mío) en cada equipo. Vacío si solo hay una persona, porque entonces
/// no hace falta distinguir, o si no se puede leer.
final nombresPorEquipoProvider = FutureProvider<Map<String, List<String>>>((
  ref,
) async {
  try {
    final filas = await ref
        .watch(ligaRepositoryProvider)
        .misJugadoresPorEquipo();
    if ({for (final f in filas) f.jugadorId}.length < 2) return const {};
    final r = <String, List<String>>{};
    for (final f in filas) {
      (r[f.equipoId] ??= []).add(f.nombre);
    }
    return r;
  } catch (_) {
    return const {};
  }
});
final misFichasProvider = FutureProvider<List<Ficha>>(
  (ref) => ref.watch(ligaRepositoryProvider).misFichas(),
);

final encuentrosProvider = FutureProvider.family<List<EncuentroVista>, String>(
  (ref, ligaId) => ref.watch(ligaRepositoryProvider).encuentros(ligaId),
);
final descansosProvider = FutureProvider.family<List<Descanso>, String>(
  (ref, ligaId) => ref.watch(ligaRepositoryProvider).descansos(ligaId),
);

/// Equipos que pasan directamente de ronda en un cuadro de eliminatoria.
final pasanDirectoProvider = FutureProvider.family<List<Descanso>, String>(
  (ref, ligaId) => ref.watch(ligaRepositoryProvider).pasanDirecto(ligaId),
);
final clasificacionProvider =
    FutureProvider.family<List<FilaClasificacion>, String>(
      (ref, ligaId) => ref.watch(ligaRepositoryProvider).clasificacion(ligaId),
    );
