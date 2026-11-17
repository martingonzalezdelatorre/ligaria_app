import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'inscripcion_repositorio.dart';

/// Inscripciones que veo: las de mis alumnos (tutor) o todas las de mi escuela (administración).
final misInscripcionesProvider =
    FutureProvider<List<InscripcionResumen>>((ref) => ref.watch(inscripcionRepositorioProvider).misInscripciones());

/// Alumnos de mis grupos (entrenador): solo nombre, nivel y grupo.
final alumnosEntrenadorProvider =
    FutureProvider<List<AlumnoEntrenador>>((ref) => ref.watch(inscripcionRepositorioProvider).misAlumnosEntrenador());
