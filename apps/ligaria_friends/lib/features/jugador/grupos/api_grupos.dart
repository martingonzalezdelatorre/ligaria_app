import '../../../core/api.dart';
import '../../../core/idioma.dart';
import 'grupos_repositorio.dart';

/// Grupos contra la API .NET de Friends.
class ApiGrupos implements GruposRepositorio {
  ApiGrupos(this._api);
  final ApiClient _api;

  @override
  String? get yo => _api.usuarioId;

  static List<Map<String, dynamic>> _lista(Object? o) => (o as List).cast<Map<String, dynamic>>();

  @override
  Future<List<Grupo>> misGrupos() => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/grupos')))
      Grupo(
        id: f['id'] as String,
        nombre: f['nombre'] as String,
        descripcion: f['descripcion'] as String?,
        codigo: f['codigoInvitacion'] as String,
        esAdmin: f['rol'] == 'ADMIN',
        miembros: (f['miembros'] as num).toInt(),
      ),
  ]);

  @override
  Future<void> crear({required String nombre, String? descripcion}) =>
      _traducir(() => _api.post('/api/grupos', {'nombre': nombre.trim(), 'descripcion': descripcion}));

  @override
  Future<void> unirse(String codigo, {String? invitador}) =>
      _traducir(() => _api.post('/api/grupos/unirse', {'codigo': codigo.trim(), 'invitador': invitador}));

  @override
  Future<List<Miembro>> miembros(String grupoId) => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/grupos/$grupoId/miembros')))
      Miembro(
        id: f['id'] as String,
        nombre: f['nombre'] as String,
        esAdmin: f['esAdmin'] as bool,
        esYo: f['esYo'] as bool,
        esCreador: f['esCreador'] as bool,
      ),
  ]);

  @override
  Future<List<Contacto>> contactos() => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/contactos'))) Contacto(id: f['id'] as String, nombre: f['nombre'] as String),
  ]);

  @override
  Future<List<Miembro>> jugadoresPosibles() => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/jugadores-posibles')))
      Miembro(id: f['id'] as String, nombre: f['nombre'] as String, esAdmin: false, esYo: f['esYo'] as bool),
  ]);

  @override
  Future<void> anadirContacto(String grupoId, String usuarioId) =>
      _traducir(() => _api.post('/api/grupos/$grupoId/miembros', {'usuarioId': usuarioId}));

  @override
  Future<void> cambiarAdmin(String grupoId, String usuarioId, bool admin) =>
      _traducir(() => _api.put('/api/grupos/$grupoId/miembros/$usuarioId/admin', {'admin': admin}));

  @override
  Future<String> regenerarCodigo(String grupoId) =>
      _traducir(() async => (await _api.post('/api/grupos/$grupoId/codigo') as Map<String, dynamic>)['codigo'] as String);

  @override
  Future<void> invitarPorEmail({required String grupoId, required String email, required String urlApp}) =>
      _traducir(() => _api.post('/api/grupos/$grupoId/invitaciones', {'email': email.trim(), 'urlApp': urlApp}));

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw GruposException(e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje);
    }
  }
}
