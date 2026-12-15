import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligaria_friends/core/api.dart';
import 'package:ligaria_friends/features/jugador/amistosos/api_amistosos.dart';
import 'package:ligaria_friends/features/jugador/estadisticas/api_estadisticas.dart';
import 'package:ligaria_friends/features/jugador/ligas/api_confirmacion.dart';
import 'package:ligaria_friends/features/jugador/ligas/api_marcador.dart';
import 'package:ligaria_friends/features/jugador/ligas/ligas_repositorio.dart';
import 'package:ligaria_friends/features/jugador/ligas/tanteo.dart';
import 'package:ligaria_friends/features/jugador/ranking/api_ranking.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt() {
  String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
  return '${b64({'alg': 'HS256'})}.${b64({'sub': 'yo-id', 'exp': exp})}.firma';
}

String _cuerpo(http.Request r) => jsonEncode(jsonDecode(r.body));
http.Response _json(Object? o, [int status = 200]) => http.Response(jsonEncode(o), status, headers: {'content-type': 'application/json'});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ApiClient> cliente(Future<http.Response> Function(http.Request) h, List<http.Request> log) async {
    final c = ApiClient(baseUrl: 'http://api.test', cliente: MockClient((r) async { log.add(r); return h(r); }));
    await c.fijarToken(_jwt());
    return c;
  }

  group('ApiAmistosos', () {
    test('lista los amistosos de un grupo', () async {
      final log = <http.Request>[];
      final api = ApiAmistosos(await cliente((r) async => _json([
        {'id': 'a1', 'grupoId': 'g1', 'deporte': 'PADEL', 'localNombre': 'Ana', 'visitanteNombre': 'Beto', 'estado': 'JUGADO',
         'setsParaGanar': 2, 'ganador': 'LOCAL', 'resultado': '6-1 6-2', 'fechaHora': null, 'lugar': 'Pista 1', 'creadoPor': 'u'},
      ]), log));
      final r = await api.amistosos('g1');
      expect(log.single.url.path, '/api/amistosos');
      expect(log.single.url.queryParameters, {'grupoId': 'g1'});
      expect((r.single.local, r.single.visitante, r.single.resultado, r.single.ganador, r.single.lugar), ('Ana', 'Beto', '6-1 6-2', 'LOCAL', 'Pista 1'));
    });

    test('crea con los jugadores de cada lado y la fecha en UTC', () async {
      final log = <http.Request>[];
      final api = ApiAmistosos(await cliente((r) async => _json({'id': 'nuevo'}), log));
      await api.crear(
        grupoId: 'g1', deporte: Deporte.padel, local: ['a', 'b'], visitante: ['c', 'd'], setsParaGanar: 2,
        fechaHora: DateTime.utc(2026, 7, 1, 18), lugar: 'Club',
      );
      expect(log.single.method, 'POST');
      expect(_cuerpo(log.single), jsonEncode({
        'grupoId': 'g1', 'deporte': 'PADEL', 'local': ['a', 'b'], 'visitante': ['c', 'd'],
        'setsParaGanar': 2, 'fechaHora': '2026-07-01T18:00:00.000Z', 'lugar': 'Club',
      }));
    });

    test('registra el resultado y guarda los puntos aparte; si estos fallan el resultado se conserva', () async {
      final log = <http.Request>[];
      final api = ApiAmistosos(await cliente((r) async => r.url.path.endsWith('/puntos') ? _json({'title': 'x'}, 500) : _json({'ganador': 'LOCAL'}), log));
      await api.registrarResultado('a1', [[6, 1], [6, 2]], puntos: 'LLVV');
      expect(log.map((r) => r.url.path), ['/api/amistosos/a1/resultado', '/api/amistosos/a1/puntos']);
      expect(_cuerpo(log.first), jsonEncode({'sets': [{'local': 6, 'visitante': 1}, {'local': 6, 'visitante': 2}]}));
      expect(_cuerpo(log.last), jsonEncode({'puntos': 'LLVV'}));
    });

    test('un error del servidor sale como LigasException con su mensaje', () async {
      final api = ApiAmistosos(await cliente((r) async => _json({'title': 'Nº de sets no válido', 'type': 'DATOS_NO_VALIDOS'}, 400), []));
      expect(() => api.registrarResultado('a1', [[6, 1]]), throwsA(isA<LigasException>().having((e) => e.toString(), 'texto', contains('sets'))));
    });
  });

  group('ApiConfirmacion', () {
    test('mapea la confirmación de cada partido por id', () async {
      final log = <http.Request>[];
      final api = ApiConfirmacion(await cliente((r) async => _json([
        {'refId': 'p1', 'total': 2, 'confirmados': 1, 'yoJuego': true, 'yoConfirmado': false, 'confirmado': false,
         'confirmaHasta': '2026-06-02T12:00:00+00:00', 'borradoAutorizado': 1, 'yoAutoriceBorrado': true},
      ]), log));
      final m = await api.delGrupo('g1');
      expect(log.single.url.queryParameters, {'grupoId': 'g1'});
      final c = m['p1']!;
      expect((c.total, c.confirmados, c.yoJuego, c.yoConfirmado, c.confirmadoServidor, c.borradoAutorizado, c.yoAutoriceBorrado), (2, 1, true, false, false, 1, true));
      expect(c.confirmaHasta!.toUtc(), DateTime.utc(2026, 6, 2, 12));
    });

    test('confirmar, autorizar y retirar el borrado envían el partido o el amistoso', () async {
      final log = <http.Request>[];
      final api = ApiConfirmacion(await cliente((r) async => r.url.path.endsWith('autorizar') ? _json({'borrado': true}) : http.Response('', 204), log));
      await api.confirmar(amistosoId: 'a1');
      expect(await api.autorizarBorrado(partidoId: 'p1'), isTrue);
      await api.retirarAutorizacionBorrado(partidoId: 'p1');
      expect(log.map((r) => r.url.path), ['/api/confirmaciones', '/api/borrados/autorizar', '/api/borrados/retirar']);
      expect(_cuerpo(log[0]), jsonEncode({'amistosoId': 'a1', 'partidoId': null}));
      expect(_cuerpo(log[1]), jsonEncode({'amistosoId': null, 'partidoId': 'p1'}));
    });
  });

  group('ApiMarcador', () {
    test('publica el tanteo y lo retira con null', () async {
      final log = <http.Request>[];
      final api = ApiMarcador(await cliente((r) async => http.Response('', 204), log));
      await api.publicar(amistosoId: 'a1', tanteo: const Tanteo(setsParaGanar: 2, juegosL: 3));
      await api.publicar(amistosoId: 'a1');
      expect(log.every((r) => r.method == 'PUT' && r.url.path == '/api/marcador'), isTrue);
      expect((jsonDecode(log[0].body) as Map)['estado']['juegosL'], 3);
      expect((jsonDecode(log[1].body) as Map)['estado'], isNull);
    });

    test('ver sondea la API y emite solo cuando cambia el tanteo', () async {
      var n = 0;
      final log = <http.Request>[];
      final api = ApiMarcador(
        await cliente((r) async {
          n++;
          if (n == 1) return http.Response('', 204);                                  // aún no se puntúa
          return _json(Tanteo(setsParaGanar: 2, juegosL: n >= 4 ? 1 : 0).toJson());    // 2 y 3 iguales; 4 cambia
        }, log),
        intervaloVer: const Duration(milliseconds: 5),
      );
      final vistos = await api.ver(amistosoId: 'a1').take(3).toList();
      expect(vistos.map((t) => t?.juegosL), [null, 0, 1]);
      expect(log.first.url.queryParameters, {'amistosoId': 'a1'});
    });

    test('enDirecto devuelve los ids del grupo y sobrevive a un fallo puntual', () async {
      var n = 0;
      final api = ApiMarcador(
        await cliente((r) async => ++n == 1 ? _json({'title': 'x'}, 500) : _json(['a1', 'p2']), []),
        intervaloDirecto: const Duration(milliseconds: 5),
      );
      expect(await api.enDirecto('g1').first, {'a1', 'p2'});
    });
  });

  group('ApiEstadisticas y ApiRanking', () {
    test('estadísticas propias y de grupo', () async {
      final log = <http.Request>[];
      final fila = {'usuarioId': 'u1', 'nombre': 'Ana', 'partidos': 3, 'ganados': 2, 'setsGanados': 5, 'setsPerdidos': 2,
        'juegosGanados': 40, 'juegosPerdidos': 30, 'partidosConPuntos': 1, 'puntosGanados': 60, 'puntosPerdidos': 41};
      final api = ApiEstadisticas(await cliente((r) async => _json(r.url.path.endsWith('mias') ? fila : [fila, {...fila, 'usuarioId': 'u2', 'nombre': 'Beto', 'ganados': 0}]), log));
      final yo = await api.mias();
      expect((yo.nombre, yo.partidos, yo.ganados, yo.setsGanados, yo.puntosPerdidos), ('Ana', 3, 2, 5, 41));
      final g = await api.grupo('g1');
      expect(g.map((e) => e.nombre), ['Ana', 'Beto']);                                // ordenadas por victorias
      expect(log.last.url.path, '/api/estadisticas/grupo/g1');
    });

    test('los cuatro rankings usan su ruta y miId sale del token', () async {
      final log = <http.Request>[];
      final api = ApiRanking(await cliente((r) async => _json([{'usuarioId': 'u1', 'nombre': 'Ana', 'jugados': 4, 'ganados': 3}]), log));
      expect(api.miId, 'yo-id');
      await api.ranking(); await api.rankingProvincia(); await api.rankingLocalidad();
      final g = await api.rankingGrupo('g1');
      expect(log.map((r) => r.url.path), ['/api/ranking/global', '/api/ranking/provincia', '/api/ranking/localidad', '/api/ranking/grupo/g1']);
      expect((g.single.nombre, g.single.jugados, g.single.ganados), ('Ana', 4, 3));
    });
  });
}
