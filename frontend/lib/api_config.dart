
import 'package:flutter/foundation.dart';

class ApiConfig {
  static const String configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static String get baseUrl {
    if (kReleaseMode && !hasProductionUrl) {
      throw StateError(
        'Release mode requires a public HTTPS API_BASE_URL.',
      );
    }

    if (configuredBaseUrl.isNotEmpty) {
      return configuredBaseUrl.replaceFirst(RegExp(r'/$'), '');
    }

    final host = defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    return 'http://$host:5001';
  }

  static bool get hasProductionUrl {
    return isProductionUrl(configuredBaseUrl);
  }

  static bool isProductionUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return false;
    }

    final host = uri.host
        .toLowerCase()
        .replaceFirst(RegExp(r'^\['), '')
        .replaceFirst(RegExp(r'\]$'), '')
        .replaceFirst(RegExp(r'\.$'), '');

    final isNumericLoopback =
        RegExp(r'^\d+(?:\.\d+){0,3}$').hasMatch(host) &&
            int.tryParse(host.split('.').first) == 127;

    return host != 'localhost' &&
        !host.endsWith('.localhost') &&
        host != '10.0.2.2' &&
        host != '0.0.0.0' &&
        host != '::' &&
        host != '::1' &&
        host != '0:0:0:0:0:0:0:0' &&
        host != '0:0:0:0:0:0:0:1' &&
        !isNumericLoopback &&
        !(RegExp(r'^\d+$').hasMatch(host) &&
            (int.tryParse(host) ?? 0) >= 0x7f000000 &&
            (int.tryParse(host) ?? 0) <= 0x7fffffff) &&
        !host.startsWith('::ffff:127.');
  }
}
