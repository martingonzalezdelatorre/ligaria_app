import '../../../core/api.dart';
import '../../../core/idioma.dart';
import '../ligas/ligas_repositorio.dart';
import 'social_repositorio.dart';

/// Búsqueda de jugadores, amigos, WhatsApp y mensajes contra la API .NET de Friends.
class ApiSocial implements SocialRepositorio {
  ApiSocial(this._api);
  final ApiClient _api;

  static List<Map<String, dynamic>> _lista(Object? o) => (o as List).cast<Map<String, dynamic>>();

  @override
  Future<List<JugadorBuscado>> buscar({String texto = '', String provincia = '', String localidad = ''}) =>
      _traducir(() async => [
        for (final f in _lista(await _api.get('/api/jugadores', query: {
          'texto': texto.trim(),
          'provincia': provincia.trim(),
          'localidad': localidad.trim(),
        })))
          JugadorBuscado(
            id: f['id'] as String,
            nombre: (f['nombre'] as String?) ?? '',
            provincia: (f['provincia'] as String?) ?? '',
            localidad: (f['localidad'] as String?) ?? '',
            esAmigo: (f['esAmigo'] as bool?) ?? false,
            tieneWhatsapp: (f['tieneWhatsapp'] as bool?) ?? false,
          ),
      ]);

  @override
  Future<void> anadirAmigo(String usuarioId) => _traducir(() => _api.post('/api/amigos/$usuarioId'));

  @override
  Future<String?> whatsapp(String usuarioId) => _traducir(() async {
    final r = await _api.get('/api/jugadores/$usuarioId/whatsapp');
    return r is Map<String, dynamic> ? r['telefono'] as String? : null;
  });

  @override
  Future<List<MensajeChat>> mensajes(String conId) => _traducir(() async => [
    for (final f in _lista(await _api.get('/api/conversaciones/$conId/mensajes')))
      MensajeChat(
        id: f['id'] as String,
        mio: f['mio'] as bool,
        texto: f['texto'] as String,
        fecha: DateTime.parse(f['fecha'] as String).toLocal(),
      ),
  ]);

  @override
  Future<void> enviar(String conId, String texto) =>
      _traducir(() => _api.post('/api/conversaciones/$conId/mensajes', {'texto': texto}));

  @override
  Future<void> marcarLeidos(String conId) => _traducir(() => _api.put('/api/conversaciones/$conId/leidos'));

  @override
  Future<List<Conversacion>> conversaciones() => _traducir(() async {
    final lista = [
      for (final f in _lista(await _api.get('/api/conversaciones')))
        Conversacion(
          conId: f['conId'] as String,
          nombre: (f['nombre'] as String?) ?? '',
          ultimo: (f['ultimo'] as String?) ?? '',
          fecha: DateTime.parse(f['fecha'] as String).toLocal(),
          sinLeer: (f['sinLeer'] as num).toInt(),
        ),
    ];
    lista.sort((a, b) => b.fecha.compareTo(a.fecha));
    return lista;
  });

  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw LigasException(e.codigo == 'CONEXION' ? l10nActual.errConexion : e.mensaje);
    }
  }
}
