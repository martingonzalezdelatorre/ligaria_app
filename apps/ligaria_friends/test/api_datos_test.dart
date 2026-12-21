import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligaria_friends/core/api.dart';
import 'package:ligaria_friends/features/jugador/ajustes/ajustes_repositorio.dart';
import 'package:ligaria_friends/features/jugador/ajustes/api_ajustes.dart';
import 'package:ligaria_friends/features/jugador/grupos/api_grupos.dart';
import 'package:ligaria_friends/features/jugador/grupos/grupos_repositorio.dart';
import 'package:ligaria_friends/features/jugador/ligas/api_ligas.dart';
import 'package:ligaria_friends/features/jugador/ligas/ligas_repositorio.dart';
import 'package:ligaria_friends/features/jugador/social/api_social.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt() {
  String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
  return '${b64({'alg': 'HS256'})}.${b64({'sub': 'yo-id', 'exp': exp})}.firma';
}

/// Cuerpo de la petición normalizado a texto JSON (evita comparar mapas de tipos distintos).
String cuerpo(http.Request r) => jsonEncode(jsonDecode(r.body));

http.Response _json(Object? o, [int status = 200]) =>
    http.Response(jsonEncode(o), status, headers: {'content-type': 'application/json'});

void main() {
  mainLigas();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ApiClient> cliente(Future<http.Response> Function(http.Request) h, List<http.Request> log) async {
    final c = ApiClient(baseUrl: 'http://api.test', cliente: MockClient((r) async { log.add(r); return h(r); }));
    await c.fijarToken(_jwt());
    return c;
  }

  group('ApiGrupos', () {
    test('lista grupos, miembros y amigos', () async {
      final log = <http.Request>[];
      final api = await cliente((r) async {
        switch (r.url.path) {
          case '/api/grupos':
            return _json([{'id': 'g1', 'nombre': 'Viernes', 'descripcion': null, 'codigoInvitacion': 'ABCDEF0123', 'rol': 'ADMIN', 'miembros': 3}]);
          case '/api/grupos/g1/miembros':
            return _json([{'id': 'u1', 'nombre': 'Ana', 'esAdmin': true, 'esYo': true, 'esCreador': true}]);
          case '/api/contactos':
            return _json([{'id': 'u2', 'nombre': 'Beto'}]);
          default:
            return _json([{'id': 'u3', 'nombre': 'Carla', 'esYo': false}]);
        }
      }, log);
      final g = ApiGrupos(api);
      expect(g.yo, 'yo-id');
      final grupo = (await g.misGrupos()).single;
      expect((grupo.nombre, grupo.codigo, grupo.esAdmin, grupo.miembros), ('Viernes', 'ABCDEF0123', true, 3));
      final m = (await g.miembros('g1')).single;
      expect((m.esAdmin, m.esYo, m.esCreador), (true, true, true));
      expect((await g.contactos()).single.nombre, 'Beto');
      expect((await g.jugadoresPosibles()).single.nombre, 'Carla');
    });

    test('crear, unirse, regenerar el código y gestionar miembros llaman a la API', () async {
      final log = <http.Request>[];
      final api = await cliente((r) async => r.url.path.endsWith('/codigo') ? _json({'codigo': 'NUEVO00000'}) : http.Response('', 204), log);
      final g = ApiGrupos(api);
      await g.crear(nombre: ' Pádel ', descripcion: 'Amigos');
      expect((log.last.method, log.last.url.path, cuerpo(log.last)), ('POST', '/api/grupos', jsonEncode({'nombre': 'Pádel', 'descripcion': 'Amigos'})));
      await g.unirse(' abc ', invitador: 'u9');
      expect((log.last.url.path, cuerpo(log.last)), ('/api/grupos/unirse', jsonEncode({'codigo': 'abc', 'invitador': 'u9'})));
      expect(await g.regenerarCodigo('g1'), 'NUEVO00000');
      await g.cambiarAdmin('g1', 'u2', true);
      expect((log.last.method, log.last.url.path, cuerpo(log.last)), ('PUT', '/api/grupos/g1/miembros/u2/admin', jsonEncode({'admin': true})));
      await g.anadirContacto('g1', 'u2');
      expect((log.last.url.path, cuerpo(log.last)), ('/api/grupos/g1/miembros', jsonEncode({'usuarioId': 'u2'})));
      await g.invitarPorEmail(grupoId: 'g1', email: ' a@x.es ', urlApp: 'https://x.es');
      expect((log.last.url.path, cuerpo(log.last)), ('/api/grupos/g1/invitaciones', jsonEncode({'email': 'a@x.es', 'urlApp': 'https://x.es'})));
    });

    test('un error de negocio llega como GruposException con el mensaje de la API', () async {
      final api = await cliente((r) async => _json({'title': 'Código de invitación no válido.', 'type': 'NO_ENCONTRADO', 'status': 404}, 404), []);
      await expectLater(
        ApiGrupos(api).unirse('X'),
        throwsA(isA<GruposException>().having((e) => e.mensaje, 'mensaje', 'Código de invitación no válido.')),
      );
    });
  });

  group('ApiSocial', () {
    test('buscar envía los filtros y mapea el resultado', () async {
      final log = <http.Request>[];
      final api = await cliente((r) async => _json([{'id': 'u1', 'nombre': 'Ana', 'provincia': 'Madrid', 'localidad': null, 'esAmigo': true, 'tieneWhatsapp': true}]), log);
      final r = (await ApiSocial(api).buscar(texto: ' ana ', provincia: 'Madrid')).single;
      expect(log.single.url.path, '/api/jugadores');
      expect(log.single.url.queryParameters['texto'], 'ana');
      expect(log.single.url.queryParameters['provincia'], 'Madrid');
      expect((r.nombre, r.provincia, r.localidad, r.esAmigo, r.tieneWhatsapp), ('Ana', 'Madrid', '', true, true));
    });

    test('whatsapp devuelve el teléfono o null cuando no se comparte (204)', () async {
      var comparte = true;
      final api = await cliente((r) async => comparte ? _json({'telefono': '600123123'}) : http.Response('', 204), []);
      final s = ApiSocial(api);
      expect(await s.whatsapp('u1'), '600123123');
      comparte = false;
      expect(await s.whatsapp('u1'), isNull);
    });

    test('mensajes y conversaciones se mapean, enviar y marcar leídos usan la ruta de la conversación', () async {
      final log = <http.Request>[];
      final api = await cliente((r) async {
        if (r.url.path == '/api/conversaciones') {
          return _json([
            {'conId': 'a', 'nombre': 'Ana', 'ultimo': 'Hola', 'fecha': '2026-01-01T10:00:00Z', 'sinLeer': 2},
            {'conId': 'b', 'nombre': 'Beto', 'ultimo': 'Ok', 'fecha': '2026-02-01T10:00:00Z', 'sinLeer': 0},
          ]);
        }
        if (r.method == 'GET') return _json([{'id': 'm1', 'mio': true, 'texto': 'Hola', 'fecha': '2026-01-01T10:00:00Z'}]);
        return http.Response('', 204);
      }, log);
      final s = ApiSocial(api);
      expect((await s.conversaciones()).map((c) => c.conId), ['b', 'a']); // la más reciente primero
      final m = (await s.mensajes('a')).single;
      expect((m.mio, m.texto), (true, 'Hola'));
      await s.enviar('a', 'Qué tal');
      expect((log.last.method, log.last.url.path, cuerpo(log.last)), ('POST', '/api/conversaciones/a/mensajes', jsonEncode({'texto': 'Qué tal'})));
      await s.marcarLeidos('a');
      expect((log.last.method, log.last.url.path), ('PUT', '/api/conversaciones/a/leidos'));
      await s.anadirAmigo('u1');
      expect((log.last.method, log.last.url.path), ('POST', '/api/amigos/u1'));
    });

    test('un 403 sale como LigasException', () async {
      final api = await cliente((r) async => _json({'title': 'No puedes escribir a esa persona.', 'type': 'PROHIBIDO', 'status': 403}, 403), []);
      await expectLater(ApiSocial(api).enviar('x', 'hola'), throwsA(isA<LigasException>()));
    });
  });

  group('ApiAjustes', () {
    test('lee los ajustes y guarda datos y preferencias', () async {
      final log = <http.Request>[];
      final api = await cliente((r) async => r.method == 'GET'
          ? _json({'email': 'a@x.es', 'nombre': 'Ana', 'apellidos': null, 'localidad': 'Getafe', 'provincia': 'Madrid', 'telefono': null,
              'rankingGlobal': true, 'rankingProvincia': false, 'rankingLocalidad': false, 'notificaciones': true, 'buscable': true, 'telefonoVisible': false})
          : http.Response('', 204), log);
      final a = ApiAjustes(api);
      final p = await a.perfil();
      expect((p.email, p.nombre, p.apellidos, p.telefono, p.rankingGlobal, p.buscable), ('a@x.es', 'Ana', '', '', true, true));
      await a.guardarDatos(nombre: ' Ana ', apellidos: '', localidad: 'Getafe', provincia: 'Madrid', telefono: ' 600123123 ');
      expect((log.last.method, log.last.url.path, (jsonDecode(log.last.body) as Map)['telefono']), ('PUT', '/api/mi-perfil', '600123123'));
      await a.establecer(Preferencia.buscable, false);
      expect((log.last.url.path, cuerpo(log.last)), ('/api/mi-perfil/preferencias', jsonEncode({'preferencia': 'buscable', 'valor': false})));
    });
  });
}

void mainLigas() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ApiClient> cliente(Future<http.Response> Function(http.Request) h, List<http.Request> log) async {
    final c = ApiClient(baseUrl: 'http://api.test', cliente: MockClient((r) async { log.add(r); return h(r); }));
    await c.fijarToken(_jwt());
    return c;
  }

  group('ApiLigas', () {
    test('lista las ligas del grupo y sus partidos y clasificación', () async {
      final api = await cliente((r) async {
        switch (r.url.path) {
          case '/api/grupos/g1/ligas':
            return _json([{'id': 'l1', 'grupoId': 'g1', 'nombre': 'Otoño', 'deporte': 'PADEL', 'modalidad': 'PAREJAS', 'estado': 'EN_CURSO',
                'setsParaGanar': 2, 'participantes': 4, 'partidos': 6, 'partidosJugados': 1, 'creadoPor': 'u1'}]);
          case '/api/ligas/l1/partidos':
            return _json([{'id': 'p1', 'ronda': 1, 'localId': 'a', 'localNombre': 'A', 'visitanteId': 'b', 'visitanteNombre': 'B',
                'estado': 'JUGADO', 'ganador': 'LOCAL', 'resultado': '6-4 6-3', 'fechaHora': '2026-01-01T10:00:00Z', 'lugar': null}]);
          default:
            return _json([
              {'participanteId': 'a', 'nombre': 'A', 'pj': 1, 'pg': 0, 'pp': 1, 'difSets': -2, 'difJuegos': -5, 'puntos': 0},
              {'participanteId': 'b', 'nombre': 'B', 'pj': 1, 'pg': 1, 'pp': 0, 'difSets': 2, 'difJuegos': 5, 'puntos': 3},
            ]);
        }
      }, []);
      final s = ApiLigas(api);
      final l = (await s.ligas('g1')).single;
      expect((l.nombre, l.deporte, l.modalidad, l.enCurso, l.partidos, l.jugados), ('Otoño', Deporte.padel, Modalidad.parejas, true, 6, 1));
      final p = (await s.partidos('l1')).single;
      expect((p.jugado, p.ganador, p.resultado, p.lugar), (true, 'LOCAL', '6-4 6-3', null));
      expect((await s.clasificacion('l1')).map((f) => f.nombre), ['A', 'B']); // el orden lo decide la API
    });

    test('crear liga, inscribir, calendario y partidos usan las rutas de la API', () async {
      final log = <http.Request>[];
      final api = await cliente((r) async => r.url.path.endsWith('/calendario') ? _json({'partidos': 6}) : http.Response('', 204), log);
      final s = ApiLigas(api);
      await s.crearLiga(grupoId: 'g1', nombre: ' Otoño ', deporte: Deporte.tenis, modalidad: Modalidad.individual, setsParaGanar: 3);
      expect((log.last.url.path, cuerpo(log.last)), ('/api/grupos/g1/ligas', jsonEncode({'nombre': 'Otoño', 'deporte': 'TENIS', 'modalidad': 'INDIVIDUAL', 'setsParaGanar': 3})));
      await s.agregarParticipante(ligaId: 'l1', nombre: ' Ana ', usuarios: ['u1']);
      expect((log.last.url.path, cuerpo(log.last)), ('/api/ligas/l1/participantes', jsonEncode({'nombre': 'Ana', 'usuarios': ['u1']})));
      await s.quitarParticipante('pt1');
      expect((log.last.method, log.last.url.path), ('DELETE', '/api/participantes/pt1'));
      expect(await s.generarCalendario('l1'), 6);
      await s.crearPartido(ligaId: 'l1', localId: 'a', visitanteId: 'b', lugar: '  ');
      expect(cuerpo(log.last), jsonEncode({'localId': 'a', 'visitanteId': 'b', 'fechaHora': null, 'lugar': null}));
      await expectLater(s.crearPartido(ligaId: 'l1', localId: 'a', visitanteId: 'a'), throwsA(isA<LigasException>()));
    });

    test('jugadoresInscritos devuelve el conjunto de ids', () async {
      final api = await cliente((r) async => _json(['u1', 'u2']), []);
      expect(await ApiLigas(api).jugadoresInscritos('l1'), {'u1', 'u2'});
    });

    test('registrar resultado envía los sets y luego guarda los puntos; sin puntos no hace la segunda llamada', () async {
      final log = <http.Request>[];
      final api = await cliente((r) async => _json({'ganador': 'LOCAL'}), log);
      final s = ApiLigas(api);
      await s.registrarResultado('p1', [[6, 4], [6, 3]]);
      expect(log.length, 1);
      expect((log.single.method, log.single.url.path, cuerpo(log.single)),
          ('PUT', '/api/partidos/p1/resultado', jsonEncode({'sets': [{'local': 6, 'visitante': 4}, {'local': 6, 'visitante': 3}]})));
      await s.registrarResultado('p1', [[6, 4], [6, 3]], puntos: 'LLLLVV');
      expect(log.length, 3);
      expect((log.last.url.path, cuerpo(log.last)), ('/api/partidos/p1/puntos', jsonEncode({'puntos': 'LLLLVV'})));
    });

    test('si fallan los puntos el resultado ya guardado no se pierde; si falla el resultado sale el error', () async {
      var falla = false;
      final api = await cliente((r) async {
        if (falla && r.url.path.endsWith('/puntos')) return _json({'title': 'Formato de puntos no válido.', 'type': 'DATOS_NO_VALIDOS', 'status': 400}, 400);
        if (r.url.path.endsWith('/resultado') && falla) return _json({'title': 'Set 1 no válido.', 'type': 'DATOS_NO_VALIDOS', 'status': 400}, 400);
        return _json({'ganador': 'LOCAL'});
      }, []);
      falla = true;
      await expectLater(ApiLigas(api).registrarResultado('p1', [[1, 1]]), throwsA(isA<LigasException>().having((e) => e.mensaje, 'mensaje', 'Set 1 no válido.')));
      falla = false;
      final api2 = await cliente((r) async => r.url.path.endsWith('/puntos') ? _json({'title': 'x', 'status': 400}, 400) : _json({'ganador': 'LOCAL'}), []);
      await ApiLigas(api2).registrarResultado('p1', [[6, 4], [6, 3]], puntos: 'LLLL'); // no lanza
    });
  });
}
