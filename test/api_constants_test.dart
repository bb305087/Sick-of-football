import 'package:flutter_test/flutter_test.dart';

import 'package:sick_of_football/core/constants/api_constants.dart';

void main() {
  group('release API URL validation', () {
    test('accepts an absolute HTTPS URL', () {
      expect(
        () => ApiConstants.validateReleaseBaseUrl('https://api.example.com'),
        returnsNormally,
      );
    });

    test('rejects HTTP URLs', () {
      expect(
        () => ApiConstants.validateReleaseBaseUrl('http://api.example.com'),
        throwsStateError,
      );
    });

    test('rejects URLs without a host', () {
      expect(
        () => ApiConstants.validateReleaseBaseUrl('https:///api'),
        throwsStateError,
      );
    });
  });
}
