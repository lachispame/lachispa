import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:lachispa/core/utils/sats_formatter.dart';

void main() {
  group('SatsFormatter', () {
    test('formats 0 and small values without separators', () {
      expect(SatsFormatter.format(0, locale: 'en'), '0');
      expect(SatsFormatter.format(1, locale: 'en'), '1');
      expect(SatsFormatter.format(999, locale: 'en'), '999');
      expect(SatsFormatter.formatWithUnit(0, locale: 'en'), '0 sats');
      expect(SatsFormatter.formatWithUnit(42, locale: 'es'), '42 sats');
    });

    test('formats large values with thousand separators across locales', () {
      expect(SatsFormatter.format(1000, locale: 'en'), '1,000');
      expect(SatsFormatter.format(125000, locale: 'en'), '125,000');
      expect(SatsFormatter.format(21000000, locale: 'en'), '21,000,000');
      expect(SatsFormatter.formatWithUnit(125000, locale: 'en'), '125,000 sats');

      for (final locale in ['es', 'de', 'fr', 'it', 'pt', 'ru']) {
        final expected = NumberFormat.decimalPattern(locale).format(125000);
        expect(SatsFormatter.format(125000, locale: locale), expected);
        expect(
          SatsFormatter.formatWithUnit(125000, locale: locale),
          '$expected sats',
        );
      }
    });

    test('handles negative values and signed formatting', () {
      expect(SatsFormatter.format(-5000, locale: 'en'), '-5,000');
      expect(
        SatsFormatter.formatSignedWithUnit(12500, isIncoming: true, locale: 'en'),
        '+12,500 sats',
      );
      expect(
        SatsFormatter.formatSignedWithUnit(-12500, isIncoming: false, locale: 'en'),
        '-12,500 sats',
      );
    });

    test('falls back safely on null, empty, or unknown locales', () {
      expect(SatsFormatter.format(125000), '125,000');
      expect(SatsFormatter.format(125000, locale: ''), '125,000');
      expect(SatsFormatter.format(125000, locale: 'xx_INVALID'), '125,000');
    });
  });
}
