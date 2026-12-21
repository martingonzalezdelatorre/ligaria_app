import 'modelos.dart';

/// Contrato de datos de la capa social. Hoy solo existe [MockComunidadRepositorio]; cuando el
/// backend ofrezca estos recursos se añade una implementación HTTP sin tocar la UI.
abstract class ComunidadRepositorio {
  Future<DatosComunidad> cargar();
}
