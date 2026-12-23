import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_friends/core/routing/transicion.dart';
import 'package:ligaria_friends/core/utils/formato.dart';
import 'package:ligaria_friends/core/widgets/navegacion.dart';
import 'package:ligaria_friends/features/community/application/comunidad_store.dart';
import 'package:ligaria_friends/features/community/data/mock_comunidad_repositorio.dart';
import 'package:ligaria_friends/features/community/domain/modelos.dart';
import 'package:ligaria_friends/features/shell/comunidad_shell.dart';
import 'package:ligaria_friends/features/shell/marco_escritorio.dart';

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
  await t.pumpWidget(MaterialApp(
      theme: ThemeData(pageTransitionsTheme: TransicionLigaria.tema),
      home: ComunidadShell(store: s),
    ));
  await s.cargar();
  await asentar(t);
}

/// Hace visible el widget (listas largas) antes de pulsarlo.
Future<void> tocar(WidgetTester t, Finder f) async {
  final r = t.getRect(f.first);
  final h = t.view.physicalSize.height;
  if (r.top < 120 || r.bottom > h - 90 || r.right > t.view.physicalSize.width) {
    await Scrollable.ensureVisible(t.element(f.first), alignment: .5);
    await t.pump();
  }
  await t.tap(f.first);
}

/// Va a un apartado en móvil: por la barra inferior o, el perfil, por el avatar.
Future<void> irA(WidgetTester t, String pestana) async {
  await t.tap(
    pestana == 'Perfil'
        ? find.bySemanticsLabel('Tu perfil').first
        : find.descendant(of: find.byType(BottomNavigation), matching: find.text(pestana)),
  );
  await asentar(t);
}

/// Entrada del menú lateral por su etiqueta accesible (en tablet solo se ve el icono).
Finder enMenu(Pattern etiqueta) => find
    .descendant(of: find.byType(MenuLateral), matching: find.bySemanticsLabel(etiqueta is String ? RegExp('^$etiqueta\$') : etiqueta))
    .first;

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
      for (final (p, titulo) in [
        ('Descubrir', 'Descubrir jugadores'),
        ('Partidos', '¿No encuentras hueco?'),
        ('Amigos', 'Quieren ser tus amigos'),
        ('Perfil', 'Tu juego'),
        ('Inicio', 'Juega esta semana'),
      ]) {
        await irA(t, p);
        expect(find.text(titulo), findsOneWidget);
        expect(t.takeException(), isNull, reason: p);
      }
    });

    testWidgets('móvil pequeño (320 px): sin desbordes, tampoco en el detalle', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(320, 640));
      for (final p in ['Descubrir', 'Amigos', 'Perfil', 'Partidos']) {
        await irA(t, p);
        expect(t.takeException(), isNull, reason: p);
      }
      await tocar(t, find.text('Tenis de sábado'));
      await asentar(t);
      expect(find.text('Tu sitio'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('móvil: el menú de la web se abre como panel y se cierra al elegir', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      expect(find.byType(MenuLateral), findsNothing);
      await t.tap(find.byTooltip('Menú'));
      await asentar(t);
      await t.tap(enMenu('Amigos'));
      await asentar(t);
      expect(find.byType(MenuLateral), findsNothing);
      expect(find.text('Quieren ser tus amigos'), findsOneWidget);
      await t.tap(find.byTooltip('Menú'));
      await asentar(t);
      await t.tap(enMenu(RegExp('Notificaciones')));
      await asentar(t);
      expect(find.text('Tus avisos.'), findsOneWidget);
      await t.tap(find.byTooltip('Volver'));
      await asentar(t);
      expect(find.byType(MenuLateral), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('ordenador: al cambiar de pantalla el menú y el contenido no se desplazan', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(1366, 900));
      final sitio = t.getTopLeft(find.byType(MenuLateral));
      await t.tap(enMenu(RegExp('Notificaciones')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      for (final e in find.byType(MenuLateral).evaluate()) {
        expect(t.getTopLeft(find.byWidget(e.widget)), sitio);
      }
      final x = t.getTopLeft(find.text('Tus avisos.'));
      await asentar(t);
      expect(t.getTopLeft(find.text('Tus avisos.')), x);
      expect(find.byType(MenuLateral), findsOneWidget);
    });

    for (final ancho in [720.0, 900.0, 1080.0, 1366.0, 1920.0]) {
      testWidgets('${ancho.round()} px: menú lateral y todas las pantallas sin desbordes', (t) async {
        final s = nuevoStore();
        await montar(t, s, tam: Size(ancho, 800));
        expect(find.byType(MenuLateral), findsOneWidget);
        expect(find.byType(BottomNavigation), findsNothing);
        for (final (menu, titulo) in [
          ('Descubrir', 'Descubrir jugadores'),
          ('Partidos', '¿No encuentras hueco?'),
          ('Amigos', 'Quieren ser tus amigos'),
          (RegExp('Tu perfil'), 'Tu juego'),
          ('Inicio', 'Juega esta semana'),
        ]) {
          await t.tap(enMenu(menu));
          await asentar(t);
          expect(find.text(titulo), findsOneWidget);
          expect(t.takeException(), isNull, reason: titulo);
        }
        for (final (menu, texto) in [('Crear partido', '¿A qué jugáis?'), (RegExp('Notificaciones'), 'Tus avisos.')]) {
          await t.tap(menu == 'Crear partido' ? find.byIcon(Icons.add).first : enMenu(menu));
          await asentar(t);
          expect(find.text(texto), findsOneWidget);
          expect(find.byType(MenuLateral), findsOneWidget);
          expect(t.takeException(), isNull, reason: texto);
        }
      });
    }

    testWidgets('ordenador: detalle con el menú a la vista, unirse y volver', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(1366, 900));
      await t.tap(enMenu('Partidos'));
      await asentar(t);
      await tocar(t, find.text('Tenis de sábado'));
      await asentar(t);
      expect(find.byType(MenuLateral), findsOneWidget);
      expect(find.text('Tu sitio'), findsOneWidget);
      await tocar(t, find.text('Unirme al partido'));
      await asentar(t);
      expect(s.inscrito(s.partido('m2')!), isTrue);
      expect(find.text('Salir del partido'), findsOneWidget);
      expect(find.text('Tu sitio'), findsNothing);
      await tocar(t, find.text('Volver'));
      await asentar(t);
      expect(find.text('¿No encuentras hueco?'), findsOneWidget);
      // Desde un detalle, el menú lleva a otra sección sin dejar pantallas apiladas.
      await tocar(t, find.text('Americana de pádel'));
      await asentar(t);
      expect(find.text('Avisarme si hay hueco'), findsOneWidget);
      await t.tap(enMenu('Amigos'));
      await asentar(t);
      expect(find.text('Quieren ser tus amigos'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('ordenador: Partidos filtra por día, deporte y texto', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(1366, 900));
      await t.tap(enMenu('Partidos'));
      await asentar(t);
      expect(find.text('6 partidos'), findsOneWidget);
      await t.tap(find.bySemanticsLabel(Formato.fechaLarga(DateTime.now())).first);
      await asentar(t);
      expect(find.text('1 partido'), findsOneWidget);
      await t.tap(find.text('Limpiar'));
      await asentar(t);
      await t.tap(find.text('Todos los deportes'));
      await asentar(t);
      await t.tap(find.text('Tenis').last);
      await asentar(t);
      expect(find.text('2 partidos'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'sábado');
      await asentar(t);
      expect(find.text('1 partido'), findsOneWidget);
    });

    testWidgets('ordenador: Descubrir filtra y «Más filtros» se abre como diálogo', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(1366, 900));
      await t.tap(enMenu('Descubrir'));
      await asentar(t);
      await t.tap(find.text('Cualquier distancia'));
      await asentar(t);
      await t.tap(find.text('Hasta 3 km'));
      await asentar(t);
      expect(s.filtros.distanciaMaxKm, 3);
      await t.tap(find.text('Más filtros'));
      await asentar(t);
      expect(find.byType(Dialog), findsOneWidget);
      await tocar(t, find.text('Aplicar filtros'));
      await asentar(t);
      expect(find.byType(Dialog), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('al estrechar la ventana vuelve la barra inferior', (t) async {
      final s = nuevoStore();
      await montar(t, s, tam: const Size(1366, 800));
      t.view.physicalSize = const Size(390, 844);
      await asentar(t);
      expect(find.byType(BottomNavigation), findsOneWidget);
      expect(find.byType(MenuLateral), findsNothing);
      expect(find.text('Juega esta semana'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Descubrir: añadir amigo confirma y cambia el botón', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Descubrir');
      expect(find.text('Descubrir jugadores'), findsOneWidget);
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
      await tocar(t, find.text('Más filtros'));
      await asentar(t);
      expect(find.text('Aplicar filtros'), findsOneWidget);
      await tocar(t, find.text('Tenis').last);
      await t.pump();
      await tocar(t, find.text('Aplicar filtros'));
      await asentar(t);
      expect(s.filtros.deporte, Disciplina.tenis);
      expect(find.text('Limpiar'), findsWidgets);
    });

    testWidgets('Amigos: pestañas y estado vacío con acción', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      for (final j in [...s.amigos]) {
        s.eliminarAmigo(j.id);
      }
      await irA(t, 'Amigos');
      expect(find.text('Todavía no has creado tu comunidad.'), findsOneWidget);
      expect(find.text('Descubrir jugadores'), findsOneWidget);
      expect(find.text('Aceptar'), findsWidgets);
      await tocar(t, find.text('Aceptar').first);
      await asentar(t);
      expect(find.textContaining('forma parte de tu comunidad'), findsOneWidget);
    });

    testWidgets('Partido: detalle, unirse y salir', (t) async {
      final s = nuevoStore();
      await montar(t, s);
      await irA(t, 'Partidos');
      expect(find.text('6 partidos'), findsOneWidget);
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
      await tocar(t, find.text('Volver'));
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
