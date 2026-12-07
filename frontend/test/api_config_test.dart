import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/api_config.dart';

void main() {
  group('ApiConfig.isProductionUrl', () {
    test('accepts a configured HTTPS host', () {
      expect(
        ApiConfig.isProductionUrl('https://api.projectshield.example/v1'),
        isTrue,
      );
    });

    test('rejects insecure, local, and Android emulator URLs', () {
      for (final url in [
        'http://api.projectshield.example',
        'https://localhost',
        'https://service.localhost',
        'https://127.0.0.1',
        'https://127.2.3.4',
        'https://127.1',
        'https://2130706433',
        'https://10.0.2.2',
        'https://[::1]',
        'https://[0:0:0:0:0:0:0:1]',
      ]) {
        expect(ApiConfig.isProductionUrl(url), isFalse, reason: url);
      }
    });
  });
}
