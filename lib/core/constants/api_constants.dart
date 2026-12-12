import 'package:flutter/foundation.dart';

class ApiConstants {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );
  static const bool allowSelfSignedCertificates = bool.fromEnvironment(
    'ALLOW_SELF_SIGNED_CERTS',
    defaultValue: false,
  );
  static const String loginEndpoint = '/api/v1/auth/login';

  static String get resolvedBaseUrl {
    var url = baseUrl;
    if (url.isEmpty) {
      if (kIsWeb) {
        url = 'http://127.0.0.1:8000';
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        url = 'http://10.0.2.2:8000';
      } else {
        url = 'http://127.0.0.1:8000';
      }
    }
    if (kReleaseMode) {
      validateReleaseBaseUrl(url);
    }
    return url;
  }

  static void validateBuildConfiguration() {
    if (kReleaseMode) {
      validateReleaseBaseUrl(baseUrl);
    }
  }

  static void validateReleaseBaseUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw StateError(
        'Release builds require API_BASE_URL to be an absolute HTTPS URL.',
      );
    }
  }
}
