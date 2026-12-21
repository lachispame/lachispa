import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/utils/sats_formatter.dart';

void main() {
  group('SatsFormatter', () {
    test('formats 0 and small values without separators', () {
      expect(SatsFormatter.format(0), '0');
      expect(SatsFormatter.format(1), '1');
      expect(SatsFormatter.format(42), '42');
      expect(SatsFormatter.format(999), '999');
      expect(SatsFormatter.formatWithUnit(0), '0 sats');
      expect(SatsFormatter.formatWithUnit(42), '42 sats');
    });

    test('formats large values with fixed comma thousand separators', () {
      expect(SatsFormatter.format(1000), '1,000');
      expect(SatsFormatter.format(125000), '125,000');
      expect(SatsFormatter.format(21000000), '21,000,000');
      expect(SatsFormatter.formatWithUnit(125000), '125,000 sats');
      expect(SatsFormatter.formatWithUnit(21000000), '21,000,000 sats');
    });

    test('handles negative values and signed formatting', () {
      expect(SatsFormatter.format(-5000), '-5,000');
      expect(
        SatsFormatter.formatSignedWithUnit(0, isIncoming: true),
        '+0 sats',
      );
      expect(
        SatsFormatter.formatSignedWithUnit(12500, isIncoming: true),
        '+12,500 sats',
      );
      expect(
        SatsFormatter.formatSignedWithUnit(-12500, isIncoming: false),
        '-12,500 sats',
      );
    });
  });
}
