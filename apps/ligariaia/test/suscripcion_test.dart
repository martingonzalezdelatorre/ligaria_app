import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligariaia/core/idioma.dart';
import 'package:ligariaia/data/suscripcion_repository.dart';
import 'package:ligariaia/features/home/aviso_suscripcion.dart';
import 'package:ligariaia/features/superadmin/suscripcion_sa.dart';

SuscripcionOrg org(
  String nombre,
  String estado, {
  String plan = 'PRUEBA',
  int? dias,
  bool gestiona = true,
}) => SuscripcionOrg(
  organizacionId: nombre,
  organizacion: nombre,
  plan: plan,
  estado: estado,
  diasRestantes: dias,
  gestiona: gestiona,
);

Widget app(List<SuscripcionOrg> lista) => ProviderScope(
  key: UniqueKey(),
  overrides: [misSuscripcionesProvider.overrideWith((ref) async => lista)],
  child: const MaterialApp(
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: Locale('es'),
    home: Scaffold(body: Column(children: [AvisoSuscripcion()])),
  ),
);

Future<void> mostrar(WidgetTester t, List<SuscripcionOrg> lista) async {
  await t.pumpWidget(app(lista));
  await t.pumpAndSettle();
}

void main() {
  const aviso = Key('aviso-suscripcion');

  testWidgets('sin organizaciones o con suscripción holgada no se avisa', (t) async {
    await mostrar(t, const []);
    expect(find.byKey(aviso), findsNothing);
    await mostrar(t, [org('Escuela A', 'PRUEBA', dias: 25)]);
    expect(find.byKey(aviso), findsNothing);
    await mostrar(t, [org('Escuela A', 'EXENTA', plan: 'EXENTO')]);
    expect(find.byKey(aviso), findsNothing);
    await mostrar(t, [org('Escuela A', 'ACTIVA', plan: 'ANUAL', dias: 200)]);
    expect(find.byKey(aviso), findsNothing);
  });

  testWidgets('el responsable ve cuántos días le quedan de prueba', (t) async {
    await mostrar(t, [org('Escuela A', 'PRUEBA', dias: 9)]);
    expect(find.byKey(aviso), findsOneWidget);
    expect(find.textContaining('Prueba gratuita de Escuela A: quedan 9 días'), findsOneWidget);
    await mostrar(t, [org('Escuela A', 'PRUEBA', dias: 1)]);
    expect(find.textContaining('queda 1 día'), findsOneWidget);
    await mostrar(t, [org('Escuela A', 'PRUEBA', dias: 0)]);
    expect(find.textContaining('termina hoy'), findsOneWidget);
  });

  testWidgets('una suscripción de pago a punto de vencer también avisa al responsable', (t) async {
    await mostrar(t, [org('Escuela A', 'ACTIVA', plan: 'MENSUAL', dias: 5)]);
    expect(find.textContaining('vence en 5 días'), findsOneWidget);
  });

  testWidgets('el resto de personas no ven avisos de prueba, solo el de solo lectura', (t) async {
    await mostrar(t, [org('Escuela A', 'PRUEBA', dias: 3, gestiona: false)]);
    expect(find.byKey(aviso), findsNothing);
    await mostrar(t, [org('Escuela A', 'CADUCADA', gestiona: false)]);
    expect(find.textContaining('Escuela A no tiene la suscripción activa'), findsOneWidget);
    expect(find.textContaining('hola@ligaria.es'), findsNothing);
  });

  testWidgets('caducada: el responsable ve cómo renovar', (t) async {
    await mostrar(t, [org('Escuela A', 'CADUCADA')]);
    expect(find.textContaining('La suscripción de Escuela A ha caducado'), findsOneWidget);
    expect(find.textContaining('hola@ligaria.es'), findsOneWidget);
  });

  testWidgets('con varias organizaciones manda la caducada, y si no, la que antes termina', (t) async {
    await mostrar(t, [
      org('Escuela A', 'PRUEBA', dias: 10),
      org('Escuela B', 'CADUCADA'),
    ]);
    expect(find.textContaining('Escuela B'), findsOneWidget);
    expect(find.textContaining('Escuela A'), findsNothing);
    await mostrar(t, [
      org('Escuela A', 'PRUEBA', dias: 10),
      org('Escuela C', 'PRUEBA', dias: 4),
    ]);
    expect(find.textContaining('Escuela C'), findsOneWidget);
  });

  testWidgets('si falla la consulta no se muestra nada ni se rompe la pantalla', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          misSuscripcionesProvider.overrideWith((ref) async => throw Exception('sin red')),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          locale: Locale('es'),
          home: Scaffold(body: AvisoSuscripcion()),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(aviso), findsNothing);
  });

  test('el JSON de la API se interpreta (fechas y estados)', () {
    final s = SuscripcionOrg.fromJson({
      'organizacionId': 'o1',
      'organizacion': 'Escuela A',
      'plan': 'PRUEBA',
      'estado': 'PRUEBA',
      'hasta': '2026-12-31T10:00:00+00:00',
      'diasRestantes': 10,
      'gestiona': true,
    });
    expect((s.gestiona, s.caducada, s.diasRestantes), (true, false, 10));
    expect(s.hasta!.toUtc().day, 31);

    final a = SuscripcionAdmin.fromJson({
      'organizacionId': 'o1',
      'nombre': 'Escuela A',
      'plan': 'MENSUAL',
      'estado': 'ACTIVA',
      'pruebaHasta': null,
      'suscripcionHasta': '2027-01-21T10:00:00+00:00',
      'diasRestantes': 31,
      'nota': null,
      'ultimoPago': null,
    });
    expect(a.hasta, a.suscripcionHasta);
    expect(resumenSuscripcion(a), startsWith('Mensual · hasta '));
  });

  test('etiquetas del panel de administración', () {
    expect(etiquetaPlan('FUNDADOR'), 'Club fundador');
    expect(etiquetaEstado('CADUCADA'), 'Caducada');
    expect(etiquetaPlan('EXENTO'), 'Exento');
  });
}
