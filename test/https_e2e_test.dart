// Real-client check against a running backend. Run with:
//   flutter test test/https_e2e_test.dart \
//     --dart-define=API_BASE_URL=https://127.0.0.1:8443 \
//     --dart-define=ALLOW_SELF_SIGNED_CERTS=true
// Skipped when API_BASE_URL is not an https URL.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:sick_of_football/core/constants/api_constants.dart';
import 'package:sick_of_football/data/datasources/api_client_factory.dart';

void main() {
  final enabled = ApiConstants.baseUrl.startsWith('https://');
  final skip = enabled ? null : 'API_BASE_URL is not https';

  test('app HTTP client reaches backend health over HTTPS', () async {
    final client = createApiClient();
    final r = await client.get(
      Uri.parse('${ApiConstants.resolvedBaseUrl}/api/v1/health'),
    );
    expect(r.statusCode, 200);
    expect(r.body, contains('ok'));
  }, skip: skip);

  test('plain client rejects the self-signed cert', () async {
    // Proves the lenient callback is limited to createApiClient().
    expect(
      http.Client().get(
        Uri.parse('${ApiConstants.resolvedBaseUrl}/api/v1/health'),
      ),
      throwsA(anything),
    );
  }, skip: skip);
}
