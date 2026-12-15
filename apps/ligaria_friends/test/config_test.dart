import 'package:flutter_test/flutter_test.dart';
import 'package:ligaria_friends/core/config.dart';

/// `flutter run` / `flutter build` a secas (sin --dart-define) deben apuntar a la API, no al modo demo.
void main() {
  test('sin dart-define la app usa la API local, no el modo demo', () {
    expect(AppConfig.configurada, isTrue);
    expect(AppConfig.demo, isFalse);
    expect(AppConfig.apiUrl, startsWith('http'));
  });
}
