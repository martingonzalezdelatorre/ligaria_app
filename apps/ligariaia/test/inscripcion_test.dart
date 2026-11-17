// Formulario multipaso de inscripción: controlador (borradores, envío, textos) y pantalla. Solo datos ficticios.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_inscripcion/ligaria_inscripcion.dart';
import 'package:ligariaia/core/auth.dart';
import 'package:ligariaia/features/inscripcion/inscripcion_controlador.dart';
import 'package:ligariaia/features/inscripcion/inscripcion_page.dart';
import 'package:ligariaia/features/inscripcion/inscripcion_repositorio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAuth implements AuthRepository {
  @override
  String? get userId => 'u1';
  @override
  String? get email => 'tutor@ejemplo.test';
  @override
  Stream<String?> get cambios => const Stream.empty();
  @override
  Stream<void> get recuperacion => const Stream.empty();
  @override
  Future<void> enviarRecuperacion(String email) async {}
  @override
  Future<void> iniciarSesion(String email, String password) async {}
  @override
  Future<void> cerrarSesion() async {}
  @override
  Future<void> cambiarPassword(String nueva) async {}
  @override
  Future<List<Pertenencia>> misPertenencias() async =>
      const [Pertenencia(escuelaId: 'org1', escuela: 'Escuela A', rol: Rol.tutor, orgTipo: 'ESCUELA')];
}

ConfigFormulario configCompleta({bool exencion = false, int version = 1}) => ConfigFormulario(
      exencionActiva: exencion,
      textos: {
        for (final t in TipoConsentimiento.values)
          ConfigFormulario.claveDe(t): TextoLegal(tipo: ConfigFormulario.claveDe(t), version: version, contenido: '[TEXTO ${ConfigFormulario.claveDe(t)}]'),
      },
    );

class FakeRepo implements InscripcionRepositorio {
  FakeRepo({this.config = const ConfigFormulario(), this.borrador});
  ConfigFormulario config;
  BorradorRemoto? borrador;
  ResultadoEnvio resultado = const ResultadoEnvio.ok();
  final guardados = <({int paso, Map<String, dynamic> datos})>[];
  Map<String, dynamic>? enviado;
  bool borrado = false;
  // roles
  List<InscripcionResumen> inscripciones = [];
  InscripcionCargada? cargada;
  List<AlumnoEntrenador> alumnos = [];
  FichaEntrenador? ficha;
  final cambiosAdmin = <Map<String, dynamic>>[];
  bool falloAdmin = false;
  // derechos
  Map<String, dynamic> exportacion = {'formato': 'x'};
  String modoSupresion = 'ELIMINADO';
  bool falloDerechos = false;
  final supresiones = <String>[];

  @override
  Future<ConfigFormulario> configuracion(String orgId) async => config;
  @override
  Future<BorradorRemoto?> obtenerBorrador(String orgId, String? jugadorId) async => borrador;
  @override
  Future<void> guardarBorrador(String orgId, String? jugadorId, int paso, Map<String, dynamic> datos) async =>
      guardados.add((paso: paso, datos: datos));
  @override
  Future<void> borrarBorrador(String orgId, String? jugadorId) async => borrado = true;
  @override
  Future<ResultadoEnvio> enviar(Map<String, dynamic> payload) async {
    enviado = payload;
    return resultado;
  }

  @override
  Future<List<InscripcionResumen>> misInscripciones() async => inscripciones;
  @override
  Future<InscripcionCargada> cargarInscripcion(String inscripcionId) async => cargada!;
  @override
  Future<void> actualizarAdministracion(String inscripcionId, {String? estado, bool cambiarGrupo = false, String? grupoEquipoId}) async {
    if (falloAdmin) throw StateError('SIN_PERMISO');
    cambiosAdmin.add({'id': inscripcionId, 'estado': estado, 'cambiarGrupo': cambiarGrupo, 'grupo': grupoEquipoId});
  }

  @override
  Future<List<AlumnoEntrenador>> misAlumnosEntrenador() async => alumnos;
  @override
  Future<FichaEntrenador> fichaEntrenador(String inscripcionId) async => ficha!;
  @override
  Future<Map<String, dynamic>> exportarAlumno(String jugadorId) async {
    if (falloDerechos) throw StateError('SIN_PERMISO');
    return exportacion;
  }

  @override
  Future<String> suprimirAlumno(String jugadorId) async {
    if (falloDerechos) throw StateError('SIN_PERMISO');
    supresiones.add(jugadorId);
    return modoSupresion;
  }
}

DateTime ahora() => DateTime(2026, 9, 1);

InscripcionControlador nuevo(FakeRepo repo, {bool admin = false}) => InscripcionControlador(
    repo: repo, orgId: 'org1', esAdministracion: admin, emailUsuario: 'tutor@ejemplo.test', ahora: ahora);

/// Rellena una inscripción completa y válida.
void rellenar(InscripcionControlador c) {
  final d = c.datos;
  d.alumno
    ..nombre = 'Alumno'
    ..apellidos = 'Ficticio'
    ..fechaNacimiento = DateTime(2015, 6, 15);
  d.deportivos
    ..nivel = Nivel.iniciacion
    ..modalidad = Modalidad.colectiva
    ..franjas = [const FranjaHoraria(2, Tramo.tarde)];
  d.tutores.first
    ..nombre = 'Tutor'
    ..apellidos = 'Ficticio'
    ..documentoNumero = '12345678Z'
    ..relacion = RelacionTutor.madre
    ..telefonoMovil = '600000001';
  d.salud
    ..emergenciaNombre = 'Contacto'
    ..emergenciaTelefono = '600000002'
    ..emergenciaParentesco = 'Abuela'
    ..alergias.ninguna = true
    ..enfermedades.ninguna = true;
  d.pago
    ..periodicidad = Periodicidad.mensual
    ..formaPago = FormaPago.transferencia;
  d.licencia.seguro = SeguroAccidentes.incluidoPorEscuela;
  for (final t in consentimientosObligatorios) {
    d.consentimientos[t] = true;
  }
}

Future<void> abrir(WidgetTester tester, FakeRepo repo) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      inscripcionRepositorioProvider.overrideWithValue(repo),
      authRepositoryProvider.overrideWithValue(FakeAuth()),
    ],
    child: const MaterialApp(home: InscripcionPage(orgId: 'org1')),
  ));
  await tester.pumpAndSettle();
}

Future<void> siguiente(WidgetTester tester, [int veces = 1]) async {
  for (var i = 0; i < veces; i++) {
    await tester.tap(find.byKey(const Key('siguiente')));
    await tester.pumpAndSettle();
  }
}

void main() {
  test('temporada: de julio en adelante es año-año+1', () {
    expect(temporadaActual(DateTime(2026, 9, 1)), '2026-2027');
    expect(temporadaActual(DateTime(2026, 6, 30)), '2025-2026');
    expect(temporadaActual(DateTime(2026, 7, 1)), '2026-2027');
  });

  group('controlador', () {
    test('al iniciar prepara al primer tutor como firmante y usuario actual (no si lo rellena la administración)', () async {
      final c = nuevo(FakeRepo());
      await c.iniciar();
      expect(c.datos.tutores.single.esFirmantePrincipal, isTrue);
      expect(c.datos.tutores.single.esUsuarioActual, isTrue);
      expect(c.datos.tutores.single.email, 'tutor@ejemplo.test');
      final a = nuevo(FakeRepo(), admin: true);
      await a.iniciar();
      expect(a.datos.tutores.single.esUsuarioActual, isFalse);
      expect(a.datos.tutores.single.email, isNull);
    });

    test('ninguna casilla de consentimiento viene premarcada', () async {
      final c = nuevo(FakeRepo(config: configCompleta()));
      await c.iniciar();
      for (final t in TipoConsentimiento.values) {
        expect(c.datos.consentimientos[t], isFalse, reason: t.name);
      }
      expect(c.validacion.valido, isFalse);
    });

    test('cambiar de paso guarda el borrador en servidor con el número de paso (nunca en el dispositivo)', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = FakeRepo();
      final c = nuevo(repo);
      await c.iniciar();
      c.datos.alumno.nombre = 'Alumno';
      await c.siguiente();
      expect(c.paso, PasoInscripcion.deportivo);
      expect(repo.guardados.single.paso, 1);
      expect(repo.guardados.single.datos['alumno']['nombre'], 'Alumno');
      await c.anterior();
      expect(c.paso, PasoInscripcion.alumno);
      expect(repo.guardados.length, 2);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty, reason: 'no se guarda nada en el dispositivo');
    });

    test('restaura el borrador y el paso; un consentimiento cuyo texto cambió de versión hay que volver a aceptarlo', () async {
      final origen = nuevo(FakeRepo(config: configCompleta()));
      await origen.iniciar();
      rellenar(origen);
      final json = origen.payload();
      final c = nuevo(FakeRepo(config: configCompleta(version: 2), borrador: BorradorRemoto(datos: json, paso: 5)));
      await c.iniciar();
      expect(c.paso, PasoInscripcion.salud);
      expect(c.borradorRestaurado, isTrue);
      expect(c.datos.alumno.nombre, 'Alumno');
      expect(c.datos.consentimientos[TipoConsentimiento.tratamientoDatos], isFalse, reason: 'el texto pasó de v1 a v2');
      final igual = nuevo(FakeRepo(config: configCompleta(), borrador: BorradorRemoto(datos: json, paso: 1)));
      await igual.iniciar();
      expect(igual.datos.consentimientos[TipoConsentimiento.tratamientoDatos], isTrue);
    });

    test('no se envía sin firma, sin obligatorios ni sin los textos legales de la escuela', () async {
      final repo = FakeRepo(config: configCompleta());
      final c = nuevo(repo);
      await c.iniciar();
      expect(await c.enviar(), isFalse);
      rellenar(c);
      expect(c.puedeEnviar, isFalse, reason: 'falta confirmar la firma');
      c.firmaConfirmada = true;
      expect(c.puedeEnviar, isTrue);
      c.datos.consentimientos[TipoConsentimiento.datosSalud] = false;
      expect(c.puedeEnviar, isFalse, reason: 'consentimiento obligatorio sin aceptar');
      expect(repo.enviado, isNull);

      final sinTextos = nuevo(FakeRepo());
      await sinTextos.iniciar();
      rellenar(sinTextos);
      sinTextos.firmaConfirmada = true;
      expect(sinTextos.textosFaltantes, containsAll(consentimientosObligatorios));
      expect(sinTextos.puedeEnviar, isFalse, reason: 'sin textos legales no se envía');
    });

    test('envío correcto: manda versiones de texto, borra el borrador y queda enviado', () async {
      final repo = FakeRepo(config: configCompleta(version: 3));
      final c = nuevo(repo);
      await c.iniciar();
      rellenar(c);
      c.firmaConfirmada = true;
      expect(await c.enviar(), isTrue);
      expect(c.enviado, isTrue);
      expect(repo.borrado, isTrue);
      final cons = (repo.enviado!['consentimientos'] as List).cast<Map>();
      expect(cons.firstWhere((x) => x['tipo'] == 'DATOS_SALUD'), {'tipo': 'DATOS_SALUD', 'aceptado': true, 'texto_version': 3});
      expect(repo.enviado!['temporada'], '2026-2027');
      expect(repo.enviado!['organizacion_id'], 'org1');
    });

    test('errores del servidor: mensaje genérico y sin datos personales; el borrador se conserva', () async {
      final repo = FakeRepo(config: configCompleta())..resultado = const ResultadoEnvio.fallo('TUTOR_EXISTENTE');
      final c = nuevo(repo);
      await c.iniciar();
      rellenar(c);
      c.datos.alumno.nombre = 'SECRETO-PRUEBA';
      c.firmaConfirmada = true;
      expect(await c.enviar(), isFalse);
      expect(c.enviado, isFalse);
      expect(repo.borrado, isFalse);
      expect(c.mensaje, mensajeErrorEnvio('TUTOR_EXISTENTE'));
      expect(c.mensaje, isNot(contains('SECRETO')));
      expect(mensajeErrorEnvio('algo raro (12345678Z)'), isNot(contains('12345678Z')));
    });

    test('fallo al cargar: error sin detalles técnicos', () async {
      final c = nuevo(_Roto());
      await c.iniciar();
      expect(c.errorCarga, isTrue);
      expect(c.cargando, isFalse);
    });

    test('avisos (campos recomendables) no bloquean el envío', () async {
      final c = nuevo(FakeRepo(config: configCompleta()));
      await c.iniciar();
      rellenar(c);
      c.firmaConfirmada = true;
      expect(c.validacion.avisos, isNotEmpty);
      expect(c.puedeEnviar, isTrue);
    });
  });

  group('pantalla', () {
    testWidgets('empieza en el paso 1 con la información de primera capa (placeholder si la escuela no la definió)', (tester) async {
      await abrir(tester, FakeRepo());
      expect(find.textContaining('Paso 1 de 9'), findsOneWidget);
      expect(find.byKey(const Key('primera-capa')), findsOneWidget);
      expect(find.textContaining('INFORMACIÓN DE PRIMERA CAPA PENDIENTE'), findsOneWidget);
    });

    testWidgets('con texto de primera capa definido, se muestra ese texto', (tester) async {
      final repo = FakeRepo(config: const ConfigFormulario(textos: {
        'INFO_PRIMERA_CAPA': TextoLegal(tipo: 'INFO_PRIMERA_CAPA', version: 1, contenido: '[RESPONSABLE] [FINALIDAD]'),
      }));
      await abrir(tester, repo);
      expect(find.text('[RESPONSABLE] [FINALIDAD]'), findsOneWidget);
    });

    testWidgets('recupera el borrador: abre en su paso con los datos', (tester) async {
      final origen = nuevo(FakeRepo());
      await origen.iniciar();
      origen.datos.alumno.nombre = 'Alumno';
      final repo = FakeRepo(borrador: BorradorRemoto(datos: origen.payload(), paso: 2));
      await abrir(tester, repo);
      expect(find.textContaining('Paso 2 de 9'), findsOneWidget);
      await tester.tap(find.byKey(const Key('anterior')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Alumno'), findsOneWidget);
    });

    testWidgets('un error solo se muestra tras intentar avanzar; los recomendables solo avisan', (tester) async {
      await abrir(tester, FakeRepo());
      expect(find.text('Obligatorio'), findsNothing);
      await siguiente(tester);
      await tester.tap(find.byKey(const Key('anterior')));
      await tester.pumpAndSettle();
      expect(find.text('Obligatorio'), findsWidgets);
      // aviso de campo recomendable (documento): visible sin bloquear
      expect(find.text('Recomendado'), findsWidgets);
    });

    testWidgets('el aviso para ≥14 años solo aparece a partir del cumpleaños (placeholder configurable)', (tester) async {
      await abrir(tester, FakeRepo());
      expect(find.byKey(const Key('aviso-14')), findsNothing);
      final fecha = find.widgetWithText(TextFormField, 'Fecha de nacimiento');
      final hoy = DateTime.now();
      String f(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
      await tester.enterText(fecha, f(DateTime(hoy.year - 14, hoy.month, hoy.day)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('aviso-14')), findsOneWidget);
      expect(find.textContaining('AVISO PARA MAYORES DE 14 AÑOS PENDIENTE'), findsOneWidget);
      await tester.enterText(fecha, f(DateTime(hoy.year - 13, hoy.month, hoy.day)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('aviso-14')), findsNothing);
    });

    testWidgets('campos condicionales: modalidad «otra», custodia compartida, domiciliación y seguro propio', (tester) async {
      final repo = FakeRepo();
      await abrir(tester, repo);
      // el estado del controlador se manipula a través de la pantalla ya montada
      final c = (tester.state(find.byType(InscripcionPage)) as dynamic).c as InscripcionControlador;
      await c.irA(PasoInscripcion.deportivo);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Indica la modalidad'), findsNothing);
      c.datos.deportivos.modalidad = Modalidad.otra;
      c.cambio();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Indica la modalidad'), findsOneWidget);

      await c.irA(PasoInscripcion.tutores);
      await tester.pumpAndSettle();
      expect(find.textContaining('Restricciones de recogida'), findsNothing);
      c.datos.alumno.custodiaCompartida = true;
      c.cambio();
      await tester.pumpAndSettle();
      expect(find.textContaining('Restricciones de recogida'), findsOneWidget);

      await c.irA(PasoInscripcion.pago);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'IBAN'), findsNothing);
      c.datos.pago.formaPago = FormaPago.domiciliacion;
      c.cambio();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'IBAN'), findsOneWidget);

      await c.irA(PasoInscripcion.licencia);
      await tester.pumpAndSettle();
      expect(find.textContaining('Número de póliza'), findsNothing);
      c.datos.licencia.seguro = SeguroAccidentes.propio;
      c.cambio();
      await tester.pumpAndSettle();
      expect(find.textContaining('Número de póliza'), findsOneWidget);
    });

    testWidgets('tutores: el segundo es opcional, hay que marcar un único firmante y se puede quitar', (tester) async {
      await abrir(tester, FakeRepo());
      await siguiente(tester, 2);
      expect(find.textContaining('Tutor 1'), findsOneWidget);
      expect(find.textContaining('Tutor 2'), findsNothing);
      await tester.tap(find.byKey(const Key('anadir-tutor')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tutor 2'), findsOneWidget);
      expect(find.byKey(const Key('principal-1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('quitar-tutor')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tutor 2'), findsNothing);
    });

    testWidgets('consentimientos: ninguna casilla marcada, texto pendiente deshabilitado y el de la escuela habilitado', (tester) async {
      final repo = FakeRepo(config: ConfigFormulario(textos: {
        'TRATAMIENTO_DATOS': const TextoLegal(tipo: 'TRATAMIENTO_DATOS', version: 1, contenido: '[TEXTO TRATAMIENTO]'),
      }));
      await abrir(tester, repo);
      await siguiente(tester, 7);
      expect(find.textContaining('Paso 8 de 9'), findsOneWidget);
      final casillas = tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)).toList();
      expect(casillas, isNotEmpty);
      expect(casillas.every((x) => x.value == false), isTrue, reason: 'ninguna casilla premarcada');
      expect(find.text('[TEXTO TRATAMIENTO]'), findsOneWidget);
      expect(find.textContaining('TEXTO PENDIENTE'), findsWidgets);
      final tratamiento = tester.widget<CheckboxListTile>(find.byKey(const ValueKey('consentimientos.tratamientoDatos')));
      final salud = tester.widget<CheckboxListTile>(find.byKey(const ValueKey('consentimientos.datosSalud')));
      expect(tratamiento.onChanged, isNotNull);
      expect(salud.onChanged, isNull, reason: 'sin texto publicado no se puede aceptar');
      // la exención solo aparece si la escuela la activa
      expect(find.textContaining('Exención de responsabilidad'), findsNothing);
    });

    testWidgets('la exención de responsabilidad aparece si la escuela la activa', (tester) async {
      await abrir(tester, FakeRepo(config: configCompleta(exencion: true)));
      await siguiente(tester, 7);
      expect(find.textContaining('Exención de responsabilidad'), findsOneWidget);
    });

    testWidgets('revisión: lista lo que falta con acceso al paso y bloquea el envío; sin textos avisa', (tester) async {
      await abrir(tester, FakeRepo());
      await siguiente(tester, 8);
      expect(find.textContaining('Paso 9 de 9'), findsOneWidget);
      expect(find.textContaining('Faltan'), findsOneWidget);
      expect(find.byKey(const Key('textos-faltantes')), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('enviar'))).onPressed, isNull);
      await tester.tap(find.byKey(const Key('ir-alumno')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Paso 1 de 9'), findsOneWidget);
    });

    testWidgets('flujo completo: rellenar, firmar y enviar; muestra confirmación y borra el borrador', (tester) async {
      final repo = FakeRepo(config: configCompleta());
      await abrir(tester, repo);
      final c = (tester.state(find.byType(InscripcionPage)) as dynamic).c as InscripcionControlador;
      rellenar(c);
      await c.irA(PasoInscripcion.revision);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sin-errores')), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('enviar'))).onPressed, isNull, reason: 'falta la firma');
      await tester.tap(find.byKey(const Key('firma')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('enviar')));
      await tester.pumpAndSettle();
      expect(find.text('Inscripción enviada'), findsOneWidget);
      expect(repo.enviado, isNotNull);
      expect(repo.borrado, isTrue);
    });

    testWidgets('guardar borrador manual avisa y no escribe en el dispositivo', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final repo = FakeRepo();
      await abrir(tester, repo);
      await tester.enterText(find.widgetWithText(TextFormField, 'Nombre'), 'Alumno');
      await tester.tap(find.byKey(const Key('guardar-borrador')));
      await tester.pumpAndSettle();
      expect(repo.guardados.last.datos['alumno']['nombre'], 'Alumno');
      expect(find.text('Borrador guardado en el servidor.'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });
  });
}

class _Roto extends FakeRepo {
  @override
  Future<ConfigFormulario> configuracion(String orgId) async => throw TimeoutException('fallo con datos (12345678Z)');
}
