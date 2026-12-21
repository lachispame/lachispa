import 'package:intl/intl.dart';

/// Shared formatter for satoshi amounts using fixed `,` thousand grouping so
/// sats displays stay consistent with dot-decimal fiat values across locales.
class SatsFormatter {
  SatsFormatter._();

  static final NumberFormat _decimalFormat = NumberFormat.decimalPattern('en_US');

  /// Formats an integer satoshi value with `,` thousand separators
  /// (e.g. `125,000`).
  static String format(int sats) {
    return _decimalFormat.format(sats);
  }

  /// Formats [sats] with the `sats` unit (e.g. `125,000 sats`).
  static String formatWithUnit(int sats) {
    return '${format(sats)} sats';
  }

  /// Formats a signed satoshi amount with `+` or `-` prefix and `sats` unit
  /// (e.g. `+12,500 sats`, `-12,500 sats`).
  static String formatSignedWithUnit(
    int sats, {
    required bool isIncoming,
  }) {
    final sign = isIncoming ? '+' : '-';
    return '$sign${format(sats.abs())} sats';
  }
}
