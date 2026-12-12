import 'package:flutter_test/flutter_test.dart';
import 'package:sick_of_football/core/utils/league_url.dart';

void main() {
  test('accepts https links to the allowlisted host and its subdomains', () {
    for (final link in [
      'https://laczynaspilke.pl/rozgrywki?season=2026',
      'https://www.laczynaspilke.pl/tabela',
    ]) {
      expect(isAllowedLeagueUrl(Uri.tryParse(link)), isTrue, reason: link);
    }
  });

  test('rejects other schemes, hosts and lookalikes', () {
    for (final link in [
      'http://laczynaspilke.pl/tabela',
      'https://evil.com/laczynaspilke.pl',
      'https://laczynaspilke.pl.evil.com/',
      'https://notlaczynaspilke.pl/',
      'https://user@laczynaspilke.pl/',
      'javascript:alert(1)',
      'file:///etc/passwd',
    ]) {
      expect(isAllowedLeagueUrl(Uri.tryParse(link)), isFalse, reason: link);
    }
    expect(isAllowedLeagueUrl(null), isFalse);
  });
}
