import 'package:ligariaia/core/idioma.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ligariaia/data/derechos_repository.dart';
import 'package:ligariaia/data/liga_repository.dart';
import 'package:ligariaia/core/api.dart';
import 'package:ligariaia/core/auth.dart';
import 'package:ligariaia/core/config.dart';
import 'package:ligariaia/core/enlaces.dart';
import 'package:ligariaia/features/auth/login_page.dart';
import 'package:ligariaia/features/auth/recuperar_pages.dart';
import 'package:ligariaia/features/cuenta/cuenta_page.dart';
import 'package:ligariaia/features/tutorial/tutorial_page.dart';
import 'package:ligariaia/features/home/home_page.dart';
import 'package:ligariaia/features/home/menu_lateral.dart';

class FakeAuth implements AuthRepository {
  FakeAuth({this.falla = false, this.errorLogin, this.perts = const []});
  final bool falla;
  final Object? errorLogin;
  List<Pertenencia> perts;
  int cierres = 0;
  int consultas = 0;
  String? ultimoEmail;
  String? nuevaPass;
  final _c = StreamController<String?>.broadcast();

  @override
  String? get userId => 'u1';
  @override
  String? get email => 'ana@x.es';
  @override
  Stream<String?> get cambios => _c.stream;
  String? emailRecuperacion;
  @override
  Stream<void> get recuperacion => const Stream.empty();
  @override
  Future<void> enviarRecuperacion(String email) async =>
      emailRecuperacion = email;
  @override
  Future<void> iniciarSesion(String email, String password) async {
    ultimoEmail = email;
    if (errorLogin != null) throw errorLogin!;
    if (falla) throw Exception('credenciales');
  }

  @override
  Future<void> cerrarSesion() async => cierres++;
  @override
  Future<void> cambiarPassword(String actual, String nueva) async =>
      nuevaPass = nueva;
  @override
  Future<void> restablecerPassword(String nueva) async => nuevaPass = nueva;
  @override
  Future<List<Pertenencia>> misPertenencias() async {
    consultas++;
    return perts;
  }
}

class MockLigas extends Mock implements LigaRepository {}

class MockDerechos extends Mock implements DerechosRepository {}

MockLigas ligasMock() => MockLigas();

Widget app(
  FakeAuth repo,
  Widget home, {
  LigaRepository? ligas,
  List<Override> overrides = const [],
}) => ProviderScope(
  overrides: [
    authRepositoryProvider.overrideWithValue(repo),
    ligaRepositoryProvider.overrideWithValue(ligas ?? ligasMock()),
    ...overrides,
  ],
  child: MaterialApp(
    localizationsDelegates: const [
      AppL10n.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppL10n.supportedLocales,
    locale: const Locale('es'),
    home: home,
  ),
);

void main() {
  testWidgets('login valida campos y llama al repositorio', (tester) async {
    final repo = FakeAuth();
    await tester.pumpWidget(app(repo, const LoginPage()));
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Introduce un correo válido'), findsOneWidget);
    expect(repo.ultimoEmail, isNull);

    await tester.enterText(find.byType(TextFormField).at(0), 'ana@x.es');
    await tester.enterText(find.byType(TextFormField).at(1), 'secreta');
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await tester.pump(
      const Duration(seconds: 1),
    ); // el fondo animado nunca se asienta
    expect(repo.ultimoEmail, 'ana@x.es');
  });

  testWidgets('login muestra error si las credenciales fallan', (tester) async {
    await tester.pumpWidget(app(FakeAuth(falla: true), const LoginPage()));
    await tester.enterText(find.byType(TextFormField).at(0), 'ana@x.es');
    await tester.enterText(find.byType(TextFormField).at(1), 'mala');
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await tester.pump(
      const Duration(seconds: 1),
    ); // el fondo animado nunca se asienta
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
  });

  group('login interpreta el type del error de la API', () {
    final l = lookupAppL10n(const Locale('es'));

    test('CREDENCIALES_INVALIDAS (401)', () {
      final e = ApiException(
        401,
        'Correo o contraseña incorrectos.',
        codigo: 'CREDENCIALES_INVALIDAS',
      );
      expect(mensajeErrorLogin(e, l), 'Correo o contraseña incorrectos.');
    });

    test('CUENTA_BLOQUEADA (423) pide escribir a info@ligaria.es', () {
      final e = ApiException(
        423,
        'Demasiados intentos fallidos. Inténtalo más tarde.',
        codigo: 'CUENTA_BLOQUEADA',
      );
      final m = mensajeErrorLogin(e, l);
      expect(m, contains('bloqueada'));
      expect(m, contains('info@ligaria.es'));
    });

    test('CONEXION, type desconocido y fallo ajeno a la API', () {
      expect(
        mensajeErrorLogin(ApiException(0, 'x', codigo: 'CONEXION'), l),
        l.loginSinConexion,
      );
      expect(
        mensajeErrorLogin(
          ApiException(500, 'Fallo interno', codigo: 'OTRO'),
          l,
        ),
        'Fallo interno',
      );
      expect(mensajeErrorLogin(Exception('x'), l), l.loginError);
    });

    testWidgets(
      'con cuenta bloqueada la pantalla muestra el aviso con el correo',
      (tester) async {
        await tester.pumpWidget(
          app(
            FakeAuth(
              errorLogin: ApiException(
                423,
                'Demasiados intentos fallidos.',
                codigo: 'CUENTA_BLOQUEADA',
              ),
            ),
            const LoginPage(),
          ),
        );
        await tester.enterText(find.byType(TextFormField).at(0), 'ana@x.es');
        await tester.enterText(find.byType(TextFormField).at(1), 'mala');
        await tester.ensureVisible(find.text('Entrar'));
        await tester.tap(find.text('Entrar'));
        await tester.pump(const Duration(seconds: 1));
        expect(find.textContaining('info@ligaria.es'), findsOneWidget);
      },
    );
  });

  testWidgets('recuperar contraseña: valida el correo y lo envía', (
    tester,
  ) async {
    final repo = FakeAuth();
    await tester.pumpWidget(app(repo, const RecuperarPasswordPage()));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Enviar enlace'));
    await tester.pump();
    expect(find.text('Introduce un correo válido'), findsOneWidget);
    expect(repo.emailRecuperacion, isNull);

    await tester.enterText(find.byType(TextFormField), 'ana@x.es');
    await tester.tap(find.text('Enviar enlace'));
    await tester.pump(const Duration(seconds: 1));
    expect(repo.emailRecuperacion, 'ana@x.es');
    expect(find.text('Revisa tu correo'), findsOneWidget);
  });

  testWidgets(
    'nueva contraseña: exige 8 caracteres, que coincidan, y la guarda',
    (tester) async {
      final repo = FakeAuth();
      await tester.pumpWidget(app(repo, const NuevaPasswordPage()));
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextFormField).at(0), 'corta');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pump();
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'una-larga-123');
      await tester.enterText(find.byType(TextFormField).at(1), 'otra-distinta');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pump();
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
      expect(repo.nuevaPass, isNull);

      await tester.enterText(find.byType(TextFormField).at(1), 'una-larga-123');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pump(const Duration(seconds: 1));
      expect(repo.nuevaPass, 'una-larga-123');
    },
  );

  test(
    'áreas por rol: cada rol abre su área y una persona con varios roles ve varias',
    () {
      expect(areasDe(const []), isEmpty);
      expect(
        areasDe(const [
          Pertenencia(escuelaId: 'a', escuela: 'A', rol: Rol.tutor),
        ]).map((a) => a.id),
        ['familia'],
      );
      final varias = areasDe(const [
        Pertenencia(escuelaId: 'a', escuela: 'A', rol: Rol.entrenador),
        Pertenencia(escuelaId: 'b', escuela: 'B', rol: Rol.tutor),
        Pertenencia(escuelaId: 'a', escuela: 'A', rol: Rol.organizadorLiga),
        Pertenencia(escuelaId: 'a', escuela: 'A', rol: Rol.adminEscuela),
        Pertenencia(escuelaId: null, escuela: null, rol: Rol.superadmin),
      ]);
      expect(varias.map((a) => a.id), [
        'familia',
        'entrenador',
        'escuela-a',
        'org-a',
        'admin-a',
        'plataforma',
      ]);
    },
  );

  test(
    'un co-organizador tiene su propia área, distinta de la de organizador de la organización',
    () {
      final areas = areasDe(const [
        Pertenencia(
          escuelaId: 'ay',
          escuela: 'Ayuntamiento',
          rol: Rol.organizadorLiga,
          orgTipo: 'AYUNTAMIENTO',
          coorganizador: true,
        ),
      ]);
      expect(areas.map((a) => a.id), ['coorg-ay']);
      expect(areas.single.titulo, 'Co-organizo');
    },
  );

  testWidgets(
    'pantalla ancha: el menú lateral aparece también con una sola área',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          FakeAuth(
            perts: const [
              Pertenencia(
                escuelaId: 'a',
                escuela: 'Club A',
                rol: Rol.adminEscuela,
              ),
            ],
          ),
          const HomePage(),
          overrides: [sesionProvider.overrideWith((ref) => Stream.value('u1'))],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(MenuLateral), findsOneWidget);
      expect(find.byKey(const Key('menu-area-0')), findsOneWidget);
      expect(find.byKey(const Key('menu-cuenta')), findsOneWidget);
      expect(find.byKey(const Key('menu-tutorial')), findsOneWidget);
    },
  );

  testWidgets(
    'pantalla ancha: cuenta y tutorial se abren dentro, sin quitar el menú lateral',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          FakeAuth(
            perts: const [
              Pertenencia(
                escuelaId: 'a',
                escuela: 'Club A',
                rol: Rol.adminEscuela,
              ),
            ],
          ),
          const HomePage(),
          overrides: [sesionProvider.overrideWith((ref) => Stream.value('u1'))],
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.byKey(const Key('menu-cuenta')));
      await tester.pumpAndSettle();
      expect(find.byType(CuentaPage), findsOneWidget);
      expect(find.byType(MenuLateral), findsOneWidget);

      // Pulsar el área activa vuelve a su pantalla principal.
      await tester.tap(find.byKey(const Key('menu-area-0')));
      // El área de escuela carga datos (sin simular aquí): basta con avanzar la animación de salida.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(CuentaPage), findsNothing);
      expect(find.byType(MenuLateral), findsOneWidget);

      await tester.tap(find.byKey(const Key('menu-tutorial')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(TutorialPage), findsOneWidget);
      expect(find.byType(MenuLateral), findsOneWidget);
    },
  );

  testWidgets('inicio sin escuela explica qué hacer', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuth()),
          sesionProvider.overrideWith((ref) => Stream.value('u1')),
        ],
        child: const MaterialApp(
          localizationsDelegates: [
            AppL10n.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppL10n.supportedLocales,
          locale: Locale('es'),
          home: HomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('no está asociada a ninguna organización'),
      findsOneWidget,
    );
  });

  group('primer contacto', () {
    Widget inicioSinOrg(FakeAuth auth) => app(
      auth,
      const HomePage(),
      overrides: [sesionProvider.overrideWith((ref) => Stream.value('u1'))],
    );

    testWidgets('login ofrece registrarse y entrar con una invitación', (
      tester,
    ) async {
      final abiertas = <Uri>[];
      await tester.pumpWidget(
        app(
          FakeAuth(),
          const LoginPage(),
          overrides: [
            abrirUrlProvider.overrideWithValue((uri) async {
              abiertas.add(uri);
              return true;
            }),
          ],
        ),
      );

      expect(
        find.text('¿Eres escuela o ayuntamiento? Regístrate'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(const Key('login-registro')));
      await tester.tap(find.byKey(const Key('login-registro')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('login-invitacion')));
      await tester.tap(find.byKey(const Key('login-invitacion')));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Tengo una invitación'), findsOneWidget);
      expect(abiertas, [
        Uri.parse(AppConfig.registroUrl),
        Uri.parse(AppConfig.familiasUrl),
      ]);
    });

    testWidgets('login avisa si no se puede abrir el enlace', (tester) async {
      await tester.pumpWidget(
        app(
          FakeAuth(),
          const LoginPage(),
          overrides: [abrirUrlProvider.overrideWithValue((_) async => false)],
        ),
      );
      await tester.ensureVisible(find.byKey(const Key('login-registro')));
      await tester.tap(find.byKey(const Key('login-registro')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('No se pudo abrir el enlace'), findsOneWidget);
    });

    testWidgets('sin organización muestra el correo con el que se entró', (
      tester,
    ) async {
      await tester.pumpWidget(inicioSinOrg(FakeAuth()));
      await tester.pumpAndSettle();

      expect(find.text('Has entrado como ana@x.es'), findsOneWidget);
      expect(find.byKey(const Key('sin-org-actualizar')), findsOneWidget);
      expect(find.byKey(const Key('sin-org-sigue')), findsNothing);
    });

    testWidgets(
      '«Ya me han invitado» vuelve a consultar y avisa si sigue igual',
      (tester) async {
        final auth = FakeAuth();
        await tester.pumpWidget(inicioSinOrg(auth));
        await tester.pumpAndSettle();
        final antes = auth.consultas;

        await tester.tap(find.byKey(const Key('sin-org-actualizar')));
        await tester.pumpAndSettle();

        expect(auth.consultas, antes + 1);
        expect(
          find.text('Todavía no hay ninguna invitación para este correo.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('al llegar la invitación desaparece la pantalla de espera', (
      tester,
    ) async {
      final auth = FakeAuth();
      await tester.pumpWidget(inicioSinOrg(auth));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sin-org-actualizar')), findsOneWidget);

      auth.perts = [
        const Pertenencia(
          escuelaId: 'esc1',
          escuela: 'Escuela A',
          rol: Rol.superadmin,
        ),
      ];
      await tester.tap(find.byKey(const Key('sin-org-actualizar')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byKey(const Key('sin-org-actualizar')), findsNothing);
      expect(find.byKey(const Key('sin-org-sigue')), findsNothing);
    });

    testWidgets('«Usar otro correo» cierra la sesión', (tester) async {
      final auth = FakeAuth();
      await tester.pumpWidget(inicioSinOrg(auth));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('sin-org-otro-correo')));
      await tester.pump();
      expect(auth.cierres, 1);
    });
  });

  testWidgets('mi cuenta: exige 8 caracteres y cambia la contraseña', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakeAuth();
    await tester.pumpWidget(app(repo, const CuentaPage()));
    await tester.scrollUntilVisible(
      find.text('Actualizar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'actual-123');
    await tester.enterText(find.byType(TextFormField).at(1), 'corta');
    await tester.ensureVisible(find.text('Actualizar'));
    await tester.pump();
    await tester.tap(find.text('Actualizar'));
    await tester.pump();
    expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
    expect(repo.nuevaPass, isNull);

    await tester.enterText(find.byType(TextFormField).at(1), 'una-larga-123');
    await tester.ensureVisible(find.text('Actualizar'));
    await tester.pump();
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(repo.nuevaPass, 'una-larga-123');
    expect(find.text('Contraseña actualizada.'), findsOneWidget);
  });

  testWidgets('mi cuenta: descarga mis datos y elimina la cuenta', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakeAuth();
    final derechos = MockDerechos();
    when(() => derechos.exportar()).thenAnswer((_) async => '{"cuenta": 1}');
    when(() => derechos.eliminarMiCuenta()).thenAnswer((_) async {});
    await tester.pumpWidget(
      app(
        repo,
        const CuentaPage(),
        overrides: [derechosRepositoryProvider.overrideWithValue(derechos)],
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('descargar-datos')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('descargar-datos')));
    await tester.pumpAndSettle();
    expect(find.text('Tus datos'), findsOneWidget);
    expect(find.textContaining('cuenta'), findsWidgets);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('eliminar-cuenta')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('eliminar-cuenta')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmar-eliminar-cuenta')));
    await tester.pumpAndSettle();
    verify(() => derechos.eliminarMiCuenta()).called(1);
    expect(repo.cierres, 1);
  });

  testWidgets('mi cuenta: en pantallas anchas se muestra en pestañas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(FakeAuth(), const CuentaPage()));
    await tester.pump();
    expect(find.byType(TabBar), findsOneWidget);
    expect(find.text('Actualizar'), findsNothing);
    await tester.tap(find.widgetWithText(Tab, 'Cambiar contraseña'));
    await tester.pumpAndSettle();
    expect(find.text('Actualizar'), findsOneWidget);
  });

  test('rolDesdeDb mapea todos los roles', () {
    for (final r in [
      'ADMINISTRADOR',
      'ORGANIZADOR_LIGAS',
      'ADMIN_ESCUELAS',
      'ENTRENADOR',
      'JUGADOR',
      'TUTOR',
    ]) {
      expect(() => rolDesdeDb(r), returnsNormally);
    }
    expect(() => rolDesdeDb('OTRO'), throwsArgumentError);
  });
}
