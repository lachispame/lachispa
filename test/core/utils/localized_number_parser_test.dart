import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/utils/localized_number_parser.dart';

void main() {
  group('LocalizedNumberParser.parse (#66)', () {
    test('parses plain integers and dot decimals', () {
      expect(LocalizedNumberParser.parse('100'), 100.0);
      expect(LocalizedNumberParser.parse('1.5'), 1.5);
      expect(LocalizedNumberParser.parse('0.25'), 0.25);
      expect(LocalizedNumberParser.parse('  42.75  '), 42.75);
    });

    test('parses comma-decimal inputs across locales', () {
      expect(LocalizedNumberParser.parse('1,5', locale: 'es'), 1.5);
      expect(LocalizedNumberParser.parse('1,5', locale: 'de'), 1.5);
      expect(LocalizedNumberParser.parse('1,5', locale: 'fr'), 1.5);
      expect(LocalizedNumberParser.parse('1,5', locale: 'en'), 1.5);
      expect(LocalizedNumberParser.parse('0,005', locale: 'es'), 0.005);
      expect(LocalizedNumberParser.parse('1 000,50', locale: 'fr'), 1000.5);
      expect(
        LocalizedNumberParser.parse('1\u00A0000,50', locale: 'ru'),
        1000.5,
      );
      expect(LocalizedNumberParser.parse('1.000,50', locale: 'de'), 1000.5);
    });

    test('parses dot-decimal inputs with comma thousands separators', () {
      expect(LocalizedNumberParser.parse('1,000.50', locale: 'en'), 1000.5);
      expect(LocalizedNumberParser.parse('1,000,000', locale: 'en'), 1000000.0);
      expect(LocalizedNumberParser.parse('1.000.000', locale: 'es'), 1000000.0);
    });

    test('disambiguates 1,000 using locale decimal separator', () {
      expect(LocalizedNumberParser.parse('1,000', locale: 'en'), 1000.0);
      expect(LocalizedNumberParser.parse('1,000', locale: 'es'), 1.0);
      expect(LocalizedNumberParser.parse('1,000', locale: 'de'), 1.0);
    });

    test('rejects empty and malformed inputs', () {
      expect(LocalizedNumberParser.parse(''), isNull);
      expect(LocalizedNumberParser.parse('   '), isNull);
      expect(LocalizedNumberParser.parse(','), isNull);
      expect(LocalizedNumberParser.parse('.'), isNull);
      expect(LocalizedNumberParser.parse('abc'), isNull);
      expect(LocalizedNumberParser.parse('1,2,3'), isNull);
      expect(LocalizedNumberParser.parse('1..5'), isNull);
      expect(LocalizedNumberParser.parse('1,2.3,4'), isNull);
      expect(LocalizedNumberParser.parse('1 2,0', locale: 'es'), isNull);
      expect(LocalizedNumberParser.parse('1,2 3', locale: 'es'), isNull);
      expect(LocalizedNumberParser.parse('1  000,50', locale: 'fr'), isNull);
      expect(LocalizedNumberParser.parse("1'000.50"), 1000.5);
      expect(LocalizedNumberParser.parse('1 000 000'), 1000000.0);
    });
  });
}
