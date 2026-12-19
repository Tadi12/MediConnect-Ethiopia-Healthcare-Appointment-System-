import 'package:flutter/foundation.dart';

class ApiConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String defaultProductionBaseUrl =
      'https://mediconnect-api-lpzi.onrender.com/api/v1';

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kReleaseMode) return defaultProductionBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000/api/v1';
    }
    return 'http://localhost:3000/api/v1';
  }

  /// Resolves a server-relative asset path (for example `/uploads/...`)
  /// against the API origin. Absolute URLs and data URIs are returned as-is.
  static String resolveAssetUrl(String? path) {
    final value = path?.trim() ?? '';
    if (value.isEmpty) return '';
    final lower = value.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('data:')) {
      return value;
    }
    final apiUri = Uri.tryParse(baseUrl);
    if (apiUri == null || apiUri.scheme.isEmpty || apiUri.host.isEmpty) {
      return value;
    }
    final origin = Uri(
      scheme: apiUri.scheme,
      host: apiUri.host,
      port: apiUri.hasPort ? apiUri.port : null,
    ).toString();
    final normalizedPath = value.startsWith('/') ? value : '/$value';
    return '$origin$normalizedPath';
  }
}
