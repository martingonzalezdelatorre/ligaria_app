import '../../../core/api.dart';
import '../../../core/idioma.dart';
import '../ligas/ligas_repositorio.dart';
import 'ajustes_repositorio.dart';

/// Datos y ajustes de la cuenta contra la API .NET de Friends.
class ApiAjustes implements AjustesRepositorio {
  ApiAjustes(this._api);
  final ApiClient _api;

  @override
  Future<PerfilUsuario> perfil() => _traducir(() async {
    final f = await _api.get('/api/mi-perfil') as Map<String, dynamic>;
    return PerfilUsuario(
      email: f['email'] as String,
      nombre: (f['nombre'] as String?) ?? '',
      apellidos: (f['apellidos'] as String?) ?? '',
      localidad: (f['localidad'] as String?) ?? '',
      provincia: (f['provincia'] as String?) ?? '',
      telefono: (f['telefono'] as String?) ?? '',
      rankingGlobal: (f['rankingGlobal'] as bool?) ?? false,
      rankingProvincia: (f['rankingProvincia'] as bool?) ?? false,
      rankingLocalidad: (f['rankingLocalidad'] as bool?) ?? false,
      notificaciones: (f['notificaciones'] as bool?) ?? true,
      buscable: (f['buscable'] as bool?) ?? false,
      telefonoVisible: (f['telefonoVisible'] as bool?) ?? false,
    );
  });

  @override
  Future<void> guardarDatos({
    required String nombre,
    required String apellidos,
    required String localidad,
    required String provincia,
    String telefono = '',
  }) => _traducir(
    () => _api.put('/api/mi-perfil', {
      'nombre': nombre.trim(),
      'apellidos': apellidos.trim(),
      'localidad': localidad.trim(),
      'provincia': provincia.trim(),
      'telefono': telefono.trim(),
    }),
  );

  @override
  Future<void> establecer(Preferencia preferencia, bool valor) =>
      _traducir(() => _api.put('/api/mi-perfil/preferencias', {'preferencia': preferencia.columna, 'valor': valor}));

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw LigasException(e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje);
    }
  }
}
