import 'package:intl/intl.dart';

/// Parses user-entered numeric amounts across locales that use either `.` or `,`
/// as the decimal separator and spaces/NBSP/dots/commas as grouping separators.
///
/// - Use [parseSats] for integer satoshi inputs: separators (`,` / `.` / spaces
///   / apostrophes / underscores) are accepted **only** as valid 3-digit
///   thousands grouping so inputs like `1,000` or `1.000` can never become `1`,
///   and fractional satoshis (e.g. `1,5` or `1.5`) are rejected.
/// - Use [parse] for fiat amounts:
///   - When both `.` and `,` appear, the last separator is the decimal point
///     and the other must form valid 3-digit integer groups (`1.000,50`,
///     `1,000.50`).
///   - A lone `.` (e.g. `1.5`, `1.000`) is always treated as a decimal
///     separator regardless of [locale], matching `double.tryParse` and Android
///     numeric keyboards that emit `.` even in comma-decimal locales.
///   - A lone `,` followed by exactly 3 digits (`1,000`) is disambiguated using
///     [locale]'s decimal separator (`1.0` in comma-decimal locales, `1000.0`
///     in dot-decimal locales).
class LocalizedNumberParser {
  LocalizedNumberParser._();

  static final RegExp _plainInteger = RegExp(r'^\d+$');
  static final RegExp _groupedSats = RegExp(
    r"^([1-9]\d{0,2})([., \u00A0\u202F\u2009'_])(\d{3})(?:\2\d{3})*$",
  );
  static final RegExp _groupingChar = RegExp(r"[ \u00A0\u202F\u2009'_]");
  static final RegExp _validGroupedWithSep = RegExp(
    r"^[1-9]\d{0,2}([ \u00A0\u202F\u2009'_])\d{3}(?:\1\d{3})*(?:[.,]\d+)?$",
  );
  static final RegExp _validChars = RegExp(r'^[\d.,]+$');

  /// Parses an integer satoshi [input], or returns `null` if malformed or
  /// fractional.
  ///
  /// Accepts plain integers (`1000`) and 3-digit grouped integers using one
  /// consistent separator (`1,000`, `1.000`, `1 000`, `1'000`, `1,000,000`).
  /// Rejects fractional amounts (`1,5`, `1.5`) and malformed grouping (`1,00`,
  /// `000,123`, `1,000.000`).
  static int? parseSats(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    var sign = '';
    var body = trimmed;
    if (body.startsWith('+') || body.startsWith('-')) {
      sign = body[0];
      body = body.substring(1);
    }
    if (body.isEmpty) return null;

    if (_plainInteger.hasMatch(body)) {
      return int.tryParse('$sign$body');
    }

    if (_groupedSats.hasMatch(body)) {
      final digitsOnly = body.replaceAll(RegExp(r"[^\d]"), '');
      return int.tryParse('$sign$digitsOnly');
    }

    return null;
  }

  /// Parses a fiat [input] into a finite [double], or returns `null` if
  /// malformed.
  ///
  /// When [locale] is provided (e.g. `'es'`, `'de'`, `'en'`), its decimal
  /// separator is used to disambiguate inputs like `'1,000'` (`1.0` in
  /// comma-decimal locales vs `1000.0` in dot-decimal locales). A lone `.` is
  /// always treated as a decimal separator (e.g. `'1.000'` -> `1.0` in `'es'`).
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
    if (body.isEmpty ||
        !_validChars.hasMatch(body) ||
        body == '.' ||
        body == ',' ||
        body.endsWith('.') ||
        body.endsWith(',')) {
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
            !intPart.startsWith('0') &&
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
    if (groups.first.isEmpty ||
        groups.first.length > 3 ||
        groups.first.startsWith('0')) {
      return false;
    }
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
