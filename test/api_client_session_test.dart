import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sick_of_football/data/datasources/api_client.dart';
import 'package:sick_of_football/data/datasources/secure_storage_service.dart';

class _MemoryStorage implements SecureStorageService {
  String? access = 'old-access';
  String? refresh = 'revoked-refresh';

  @override
  Future<String?> readAccessToken() async => access;

  @override
  Future<String?> readRefreshToken() async => refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clearTokens() async => access = refresh = null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  tearDown(() => ApiClient.onSessionExpired = null);

  test('rejected refresh clears tokens and reports expired session', () async {
    final storage = _MemoryStorage();
    var expired = 0;
    ApiClient.onSessionExpired = () => expired++;
    final client = ApiClient(
      storage: storage,
      client: MockClient((_) async => http.Response('{"detail":"invalid_token"}', 401)),
    );

    await expectLater(
      client.get('/api/v1/users/me', accessToken: 'old-access'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
    );
    expect(storage.access, isNull);
    expect(storage.refresh, isNull);
    expect(expired, 1);
  });
}
