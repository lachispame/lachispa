import 'package:intl/intl.dart';

/// Parses user-entered numeric amounts across locales that use either `.` or `,`
/// as the decimal separator and spaces/NBSP/dots/commas as grouping separators.
class LocalizedNumberParser {
  LocalizedNumberParser._();

  static final RegExp _groupingChar = RegExp(r"[\s\u00A0\u202F\u2009'_]");
  static final RegExp _validGroupedWithSep = RegExp(
    r"^\d{1,3}(?:[\s\u00A0\u202F\u2009'_]\d{3})+(?:[.,]\d+)?$",
  );
  static final RegExp _validChars = RegExp(r'^[+-]?[\d.,]+$');

  /// Parses [input] into a finite [double], or returns `null` if malformed.
  ///
  /// When [locale] is provided (e.g. `'es'`, `'de'`, `'en'`), its decimal
  /// separator is used to disambiguate inputs like `'1,000'` (1.0 in comma-
  /// decimal locales vs 1000.0 in dot-decimal locales).
  static double? parse(String input, {String? locale}) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    var sign = '';
    var rawBody = trimmed;
    if (rawBody.startsWith('+') || rawBody.startsWith('-')) {
      sign = rawBody[0];
      rawBody = rawBody.substring(1);
    }
    if (rawBody.isEmpty) return null;

    if (_groupingChar.hasMatch(rawBody)) {
      if (!_validGroupedWithSep.hasMatch(rawBody)) {
        return null;
      }
      rawBody = rawBody.replaceAll(_groupingChar, '');
    }

    final body = rawBody;
    if (body.isEmpty || !_validChars.hasMatch(body) || body == '.' || body == ',') {
      return null;
    }

    final hasDot = body.contains('.');
    final hasComma = body.contains(',');

    String normalized;
    if (hasDot && hasComma) {
      // Whichever separator appears last is the decimal separator;
      // the other must be valid 3-digit grouping separators.
      final lastDot = body.lastIndexOf('.');
      final lastComma = body.lastIndexOf(',');
      final decimalSep = lastComma > lastDot ? ',' : '.';
      final groupSep = decimalSep == ',' ? '.' : ',';

      final parts = body.split(decimalSep);
      if (parts.length != 2) return null;
      final intPart = parts[0];
      final fracPart = parts[1];
      if (fracPart.contains(groupSep)) return null;
      if (!_isValidGroupedInteger(intPart, groupSep)) return null;

      normalized = '${intPart.replaceAll(groupSep, '')}.$fracPart';
    } else if (hasComma) {
      final parts = body.split(',');
      if (parts.length > 2) {
        // Multiple commas: only valid as 3-digit grouping separators.
        if (!_isValidGroupedInteger(body, ',')) return null;
        normalized = body.replaceAll(',', '');
      } else {
        // Single comma.
        final intPart = parts[0];
        final fracPart = parts[1];
        final isAmbiguousThousands =
            intPart.isNotEmpty &&
            intPart != '0' &&
            intPart.length <= 3 &&
            fracPart.length == 3;
        if (isAmbiguousThousands && !_localeUsesCommaDecimal(locale)) {
          normalized = '$intPart$fracPart';
        } else {
          normalized = '$intPart.$fracPart';
        }
      }
    } else if (hasDot) {
      final parts = body.split('.');
      if (parts.length > 2) {
        // Multiple dots: only valid as 3-digit grouping separators.
        if (!_isValidGroupedInteger(body, '.')) return null;
        normalized = body.replaceAll('.', '');
      } else {
        normalized = body;
      }
    } else {
      normalized = body;
    }

    final parsed = double.tryParse('$sign$normalized');
    if (parsed == null || !parsed.isFinite) return null;
    return parsed;
  }

  static bool _isValidGroupedInteger(String value, String groupSep) {
    if (value.isEmpty) return false;
    final groups = value.split(groupSep);
    if (groups.first.isEmpty || groups.first.length > 3) return false;
    for (var i = 1; i < groups.length; i++) {
      if (groups[i].length != 3) return false;
    }
    return true;
  }

  static bool _localeUsesCommaDecimal(String? locale) {
    if (locale == null || locale.isEmpty) return false;
    try {
      return NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP == ',';
    } catch (_) {
      return false;
    }
  }
}
