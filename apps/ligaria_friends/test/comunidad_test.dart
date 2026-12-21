import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_friends/features/community/application/comunidad_store.dart';
import 'package:ligaria_friends/features/community/data/mock_comunidad_repositorio.dart';
import 'package:ligaria_friends/features/community/domain/modelos.dart';
import 'package:ligaria_friends/features/shell/comunidad_shell.dart';

ComunidadStore nuevoStore({bool fallar = false}) => ComunidadStore(
  repo: MockComunidadRepositorio(latencia: Duration.zero, fallar: fallar),
);

Future<void> asentar(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 400));
  }
}

Future<void> montar(WidgetTester t, ComunidadStore s, {Size tam = const Size(390, 844)}) async {
  t.view.physicalSize = tam;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: ComunidadShell(store: s)));
  await s.cargar();
  await asentar(t);
}

/// Hace visible el widget (listas largas) antes de pulsarlo.
Future<void> tocar(WidgetTester t, Finder f) async {
  final r = t.getRect(f.first);
  final h = t.view.physicalSize.height;
  if (r.top < 120 || r.bottom > h - 90) {
    await Scrollable.ensureVisible(t.element(f.first), alignment: .5);
    await t.pump();
  }
  await t.tap(f.first);
}

Future<void> irA(WidgetTester t, String pestana) async {
  await t.tap(find.text(pestana).first);
  await asentar(t);
}

void main() {
  group('ComunidadStore', () {
    test('solicitudes: enviar, aceptar y rechazar cambian de lista', () async {
      final s = nuevoStore();
      await s.cargar();
      expect(s.estado('p5'), EstadoAmistad.ninguna);
      s.enviarSolicitud('p5');
      expect(s.enviadas.map((j) => j.id), contains('p5'));
      s.cancelarSolicitud('p5');
      expect(s.estado('p5'), EstadoAmistad.ninguna);
      s.aceptarSolicitud('p3');
      expect(s.amigos.map((j) => j.id), contains('p3'));
      s.rechazarSolicitud('p8');
      expect(s.recibidas, isEmpty);
    });

    test('filtros y orden de jugadores', () async {
      final s = nuevoStore();
      await s.cargar();
      expect(s.resultados.first.id, 'p1'); // el más cercano
      s.filtrar(const FiltrosJugadores(deporte: Disciplina.tenis));
      expect(s.resultados.every((j) => j.niveles.containsKey(Disciplina.tenis)), isTrue);
      s.filtrar(FiltrosJugadores.ninguno.copyWith(distanciaMaxKm: 3));
      expect(s.resultados.every((j) => j.distanciaKm <= 3), isTrue);
      s.filtrar(FiltrosJugadores.ninguno);
      s.buscar('marta');
      expect(s.resultados.single.nombre, 'Marta Gil');
      s.buscar('');
      s.ordenar(Orden.nuevos);
      expect(s.resultados.first.desde, 2026);
    });

    test('unirse y salir de un partido; el completo no admite a nadie más', () async {
      final s = nuevoStore();
      await s.cargar();
      await s.unirse('m1');
      expect(s.inscrito(s.partido('m1')!), isTrue);
      expect(s.partido('m1')!.estado, EstadoPartido.completo);
      await s.salir('m1');
      expect(s.partido('m1')!.libres, 1);
      await s.unirse('m6'); // cancelado
      expect(s.inscrito(s.partido('m6')!), isFalse);
    });

    test('crear partido lo publica con el usuario como organizador', () async {
      final s = nuevoStore();
      await s.cargar();
      final b = BorradorPartido()
        ..deporte = Disciplina.padel
        ..dia = DateTime.now().add(const Duration(days: 2))
        ..hora = const TimeOfDay(hour: 19, minute: 30)
        ..club = s.clubes.first
        ..pista = 'Pista 1';
      final p = await s.crear(b);
      expect(s.partido(p.id)!.organizadorId, s.yo.id);
      expect(p.inscritos, [s.yo.id]);
      expect(p.libres, 3);
    });
  });

  group('Interfaz', () {
    testWidgets('móvil: recorre las cinco secciones sin errores de layout', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      expect(find.text('Encuentra tu comunidad.'), findsOneWidget);
      expect(find.text('Jugadores cerca de ti'), findsOneWidget);
      for (final p in ['Descubrir', 'Partidos', 'Amigos', 'Perfil', 'Inicio']) {
        await irA(t, p);
        expect(t.takeException(), isNull, reason: p);
      }
    });

    testWidgets('escritorio: dos columnas y navegación lateral sin overflow', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(1366, 800));
      expect(find.text('MENÚ'), findsOneWidget);
      for (final p in ['Descubrir', 'Partidos', 'Amigos', 'Perfil', 'Inicio']) {
        await irA(t, p);
        expect(t.takeException(), isNull, reason: p);
      }
    });

    testWidgets('escritorio: Descubrir con filtros inline y Partidos en dos columnas', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(1280, 800));
      await irA(t, 'Descubrir');
      expect(find.text('Filtros'), findsOneWidget);
      await irA(t, 'Partidos');
      expect(t.takeException(), isNull);
    });

    testWidgets('Descubrir: añadir amigo confirma y cambia el botón', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Descubrir');
      expect(find.text('Descubre jugadores.'), findsOneWidget);
      await tocar(t, find.text('Añadir').first);
      await asentar(t);
      expect(find.textContaining('Solicitud enviada a'), findsOneWidget);
      expect(s.enviadas.length, 2);
      expect(find.text('Enviada'), findsWidgets);
    });

    testWidgets('Descubrir: el panel de filtros se abre y aplica', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Descubrir');
      await tocar(t, find.text('Filtros'));
      await asentar(t);
      expect(find.text('Aplicar filtros'), findsOneWidget);
      await tocar(t, find.text('Tenis').last);
      await t.pump();
      await tocar(t, find.text('Aplicar filtros'));
      await asentar(t);
      expect(s.filtros.deporte, Disciplina.tenis);
      expect(find.text('Filtros · 1'), findsOneWidget);
    });

    testWidgets('Amigos: pestañas y estado vacío con acción', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      for (final j in [...s.amigos]) {
        s.eliminarAmigo(j.id);
      }
      await irA(t, 'Amigos');
      expect(find.text('Tu comunidad.'), findsOneWidget);
      expect(find.text('Todavía no has creado tu comunidad.'), findsOneWidget);
      expect(find.text('Descubrir jugadores'), findsOneWidget);
      await tocar(t, find.text('Solicitudes recibidas'));
      await asentar(t);
      expect(find.text('Aceptar'), findsWidgets);
      await tocar(t, find.text('Aceptar').first);
      await asentar(t);
      expect(find.textContaining('forma parte de tu comunidad'), findsOneWidget);
    });

    testWidgets('Partido: detalle, unirse y salir', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Partidos');
      expect(find.text('Hay partido.'), findsOneWidget);
      await tocar(t, find.text('Tenis de sábado'));
      await asentar(t);
      expect(find.text('Unirme al partido'), findsOneWidget);
      await tocar(t, find.text('Unirme al partido'));
      await asentar(t);
      expect(find.text('Salir del partido'), findsOneWidget);
      expect(s.inscrito(s.partido('m2')!), isTrue);
    });

    testWidgets('Partido: estados cancelado y completo', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Partidos');
      await tocar(t, find.text('Pádel anulado por lluvia'));
      await asentar(t);
      expect(find.text('Partido cancelado'), findsOneWidget);
      expect(find.textContaining('se ha cancelado'), findsOneWidget);
      await tocar(t, find.byTooltip('Volver'));
      await asentar(t);
      await tocar(t, find.text('Americana de pádel'));
      await asentar(t);
      expect(find.text('Avisarme si hay hueco'), findsOneWidget);
    });

    testWidgets('Crear partido: asistente de cinco pasos publica y abre el detalle', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Partidos');
      await tocar(t, find.text('Crear'));
      await asentar(t);
      expect(find.text('¿A qué jugáis?'), findsOneWidget);
      await tocar(t, find.text('Continuar'));
      await t.pump();
      expect(find.text('¿A qué jugáis?'), findsOneWidget, reason: 'sin deporte no avanza');
      await tocar(t, find.text('Pádel'));
      await tocar(t, find.text('Continuar'));
      await asentar(t);
      expect(find.text('¿Cuándo?'), findsOneWidget);
      // Mañana (índice 1) y primera hora disponible.
      await t.pump();
      expect(find.text('Elige primero el día.'), findsOneWidget);
      final manana = DateTime.now().add(const Duration(days: 1));
      await tocar(t, find.text('${manana.day}').first);
      await t.pump();
      await tocar(t, find.text('09:30'));
      await tocar(t, find.text('Continuar'));
      await asentar(t);
      expect(find.text('¿Dónde?'), findsOneWidget);
      await tocar(t, find.text('Club Pádel Getafe Norte'));
      await t.pump();
      await tocar(t, find.text('Pista 2'));
      await tocar(t, find.text('Continuar'));
      await asentar(t);
      expect(find.text('Los detalles.'), findsOneWidget);
      await tocar(t, find.text('Continuar'));
      await asentar(t);
      expect(find.text('Revisa y publica.'), findsOneWidget);
      await tocar(t, find.text('Publicar partido'));
      await asentar(t);
      expect(find.text('Partido publicado. Tu comunidad ya puede apuntarse.'), findsOneWidget);
      expect(s.misPartidos.any((p) => p.organizadorId == s.yo.id), isTrue);
      expect(t.takeException(), isNull);
    });

    testWidgets('Perfil de jugador: secciones y acciones', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Descubrir');
      await tocar(t, find.text('Sofía Navarro').first);
      await asentar(t);
      expect(find.text('Sofía Navarro'), findsOneWidget);
      expect(find.text('Deportes'), findsOneWidget);
      expect(find.text('Enviar mensaje'), findsOneWidget);
      expect(find.text('Invitar a partido'), findsOneWidget);
      await tocar(t, find.text('Invitar a partido'));
      await asentar(t);
      expect(find.text('Invitar a Sofía'), findsOneWidget);
    });

    testWidgets('Estado de error con reintento', (t) async {
      final s = nuevoStore(fallar: true);
      await montar(t, s);
      expect(find.text('No hemos podido cargar los datos.'), findsOneWidget);
    });

    testWidgets('Notificaciones desde la cabecera', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await tocar(t, find.bySemanticsLabel(RegExp('Notificaciones')).first);
      await asentar(t);
      expect(find.text('Tus avisos.'), findsOneWidget);
      await tocar(t, find.text('Marcar como leídos'));
      await asentar(t);
      expect(s.avisosSinLeer, 0);
    });
  });
}
