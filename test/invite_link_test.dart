import 'package:flutter_test/flutter_test.dart';
import 'package:sick_of_football/core/utils/invite_link.dart';

void main() {
  const token = 'abcDEF123_-abcDEF123_-abcDEF123_-';

  test('accepts a valid invite link', () {
    expect(inviteTokenFromUri(Uri.parse('bklasa://invite/$token')), token);
  });

  test('rejects other schemes, hosts and malformed tokens', () {
    for (final link in [
      'https://invite/$token',
      'bklasa://login/$token',
      'bklasa://invite/',
      'bklasa://invite/short',
      'bklasa://invite/$token/extra',
      'bklasa://invite/$token?redirect=evil',
      'bklasa://invite/${token}%3Cscript%3E',
    ]) {
      expect(inviteTokenFromUri(Uri.parse(link)), isNull, reason: link);
    }
  });
}
