
/// Jugador encontrado en la búsqueda (solo quienes activan su visibilidad en Ajustes).
class JugadorBuscado {
  const JugadorBuscado({
    required this.id,
    required this.nombre,
    this.provincia = '',
    this.localidad = '',
    this.esAmigo = false,
    this.tieneWhatsapp = false,
  });
  final String id, nombre, provincia, localidad;
  final bool esAmigo, tieneWhatsapp;

  /// «Localidad, Provincia» con lo que haya.
  String get zona => [localidad, provincia].where((s) => s.isNotEmpty).join(', ');
}

class MensajeChat {
  const MensajeChat({
    required this.id,
    required this.mio,
    required this.texto,
    required this.fecha,
  });
  final String id, texto;
  final bool mio;
  final DateTime fecha;
}

class Conversacion {
  const Conversacion({
    required this.conId,
    required this.nombre,
    required this.ultimo,
    required this.fecha,
    required this.sinLeer,
  });
  final String conId, nombre, ultimo;
  final DateTime fecha;
  final int sinLeer;
}

/// Búsqueda de jugadores, amigos, WhatsApp y mensajes internos.
/// [ApiSocial] en producción, [SocialDemo] en demo.
abstract class SocialRepositorio {
  /// Lo fija `main()`; por defecto, en memoria.
  static SocialRepositorio instancia = SocialDemo();

  Future<List<JugadorBuscado>> buscar({
    String texto = '',
    String provincia = '',
    String localidad = '',
  });

  /// Añade a alguien a tus amigos (contactos).
  Future<void> anadirAmigo(String usuarioId);

  /// Teléfono para WhatsApp, o `null` si la persona no lo comparte.
  Future<String?> whatsapp(String usuarioId);

  Future<List<MensajeChat>> mensajes(String conId);
  Future<void> enviar(String conId, String texto);
  Future<void> marcarLeidos(String conId);
  Future<List<Conversacion>> conversaciones();
}

class SocialDemo implements SocialRepositorio {
  static const _jugadores = [
    JugadorBuscado(
      id: 'u1',
      nombre: 'Lucía Pérez',
      provincia: 'Madrid',
      localidad: 'Getafe',
      esAmigo: true,
      tieneWhatsapp: true,
    ),
    JugadorBuscado(
      id: 'u2',
      nombre: 'Carlos Ruiz',
      provincia: 'Madrid',
      localidad: 'Leganés',
      tieneWhatsapp: true,
    ),
    JugadorBuscado(
      id: 'u3',
      nombre: 'Marta Gil',
      provincia: 'Valencia',
      localidad: 'Gandía',
    ),
    JugadorBuscado(
      id: 'u5',
      nombre: 'Íñigo Etxeberria',
      provincia: 'Bizkaia',
      localidad: 'Bilbao',
    ),
  ];

  final _amigos = <String>{'u1'};
  final _msgs = <({String con, bool mio, String texto, DateTime fecha})>[];

  @override
  Future<List<JugadorBuscado>> buscar({
    String texto = '',
    String provincia = '',
    String localidad = '',
  }) async {
    final t = texto.trim().toLowerCase();
    final loc = localidad.trim().toLowerCase();
    return [
      for (final j in _jugadores)
        if ((t.isEmpty || j.nombre.toLowerCase().contains(t)) &&
            (provincia.isEmpty || j.provincia == provincia) &&
            (loc.isEmpty || j.localidad.toLowerCase().contains(loc)))
          JugadorBuscado(
            id: j.id,
            nombre: j.nombre,
            provincia: j.provincia,
            localidad: j.localidad,
            esAmigo: _amigos.contains(j.id),
            tieneWhatsapp: j.tieneWhatsapp,
          ),
    ];
  }

  @override
  Future<void> anadirAmigo(String usuarioId) async => _amigos.add(usuarioId);

  @override
  Future<String?> whatsapp(String usuarioId) async =>
      _jugadores.any((j) => j.id == usuarioId && j.tieneWhatsapp)
      ? '600123123'
      : null;

  @override
  Future<List<MensajeChat>> mensajes(String conId) async => [
    for (final (i, m) in _msgs.indexed)
      if (m.con == conId)
        MensajeChat(id: '$i', mio: m.mio, texto: m.texto, fecha: m.fecha),
  ];

  @override
  Future<void> enviar(String conId, String texto) async => _msgs.add((
    con: conId,
    mio: true,
    texto: texto.trim(),
    fecha: DateTime.now(),
  ));

  @override
  Future<void> marcarLeidos(String conId) async {}

  @override
  Future<List<Conversacion>> conversaciones() async {
    final porCon = <String, Conversacion>{};
    for (final m in _msgs) {
      final nombre = _jugadores
          .firstWhere(
            (j) => j.id == m.con,
            orElse: () => JugadorBuscado(id: m.con, nombre: 'Amigo'),
          )
          .nombre;
      porCon[m.con] = Conversacion(
        conId: m.con,
        nombre: nombre,
        ultimo: m.texto,
        fecha: m.fecha,
        sinLeer: 0,
      );
    }
    return porCon.values.toList().reversed.toList();
  }
}
