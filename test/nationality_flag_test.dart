import 'package:flutter_test/flutter_test.dart';
import 'package:sick_of_football/core/utils/nationality_flag.dart';

void main() {
  test('maps nationality names and ISO country codes to flag emoji', () {
    expect(flagEmojiForNationality('Polish'), '🇵🇱');
    expect(flagEmojiForNationality('Polak'), '🇵🇱');
    expect(flagEmojiForNationality('  pl '), '🇵🇱');
    expect(flagEmojiForNationality('United States'), '🇺🇸');
    expect(flagEmojiForNationality('Iceland'), '🇮🇸');
    expect(countryNameForNationality('JP'), 'Japan');
  });

  test('returns no flag for missing or unrecognized nationality', () {
    expect(flagEmojiForNationality(null), isNull);
    expect(flagEmojiForNationality(' '), isNull);
    expect(flagEmojiForNationality('Football fan'), isNull);
  });
}
