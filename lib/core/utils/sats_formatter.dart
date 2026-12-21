import 'package:intl/intl.dart';

/// Shared formatter for satoshi amounts with locale-aware thousand separators.
class SatsFormatter {
  SatsFormatter._();

  /// Formats an integer satoshi value using locale-appropriate thousand
  /// separators (falling back to `en_US` if [locale] is null or unsupported).
  static String format(int sats, {String? locale}) {
    final normalized = (locale == null || locale.trim().isEmpty)
        ? 'en_US'
        : locale.trim();
    try {
      return NumberFormat.decimalPattern(normalized).format(sats);
    } catch (_) {
      return NumberFormat.decimalPattern('en_US').format(sats);
    }
  }

  /// Formats [sats] with the `sats` unit (e.g. `125,000 sats`).
  static String formatWithUnit(int sats, {String? locale}) {
    return '${format(sats, locale: locale)} sats';
  }

  /// Formats a signed satoshi amount with `+` or `-` prefix and `sats` unit.
  static String formatSignedWithUnit(
    int sats, {
    required bool isIncoming,
    String? locale,
  }) {
    final sign = isIncoming ? '+' : '-';
    return '$sign${format(sats.abs(), locale: locale)} sats';
  }
}
