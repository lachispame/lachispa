/// Helpers that keep credentials out of application logs.
///
/// Nothing in this project may print API keys, JWTs, passwords, cookies or
/// request/response bodies that may contain them. Use [redactForLog] before
/// logging any map (headers, request body, response body) and [redactText]
/// before logging free-form strings that may embed a credential.
library;

const String redactedPlaceholder = '<redacted>';

/// Key fragments that identify a credential. Matching is case-insensitive and
/// substring-based, so `X-Api-Key`, `adminKey` and `admin_key` all match.
const List<String> _sensitiveKeyFragments = <String>[
  'authorization',
  'cookie',
  'password',
  'passwd',
  'secret',
  'token',
  'api_key',
  'api-key',
  'apikey',
  'admin_key',
  'adminkey',
  'invoice_key',
  'invoicekey',
  'inkey',
  'challenge',
  'preimage',
  'bolt11',
  'recovery_codes',
  'recoverycodes',
];

bool isSensitiveKey(String key) {
  final lower = key.toLowerCase();
  return lower == 'usr' || _sensitiveKeyFragments.any(lower.contains);
}

/// Returns a log-safe copy of [value].
///
/// Maps have values under sensitive keys replaced; lists are walked; strings
/// are scrubbed with [redactText]. Other values are returned unchanged.
Object? redactForLog(Object? value) {
  if (value is Map) {
    final result = <String, Object?>{};
    value.forEach((key, entry) {
      final name = key.toString();
      result[name] = isSensitiveKey(name)
          ? redactedPlaceholder
          : redactForLog(entry);
    });
    return result;
  }
  if (value is Iterable) {
    return value.map(redactForLog).toList();
  }
  if (value is String) {
    return redactText(value);
  }
  return value;
}

final RegExp _bearerPattern = RegExp(
  r'(bearer\s+)[A-Za-z0-9\-._~+/]+=*',
  caseSensitive: false,
);

// Keep this list in sync with `_sensitiveKeyFragments`; it is the text form of
// the same credential names, plus the header names used in free-form logs.
const String _secretKeyPattern =
    r'''(?:authorization|proxy-authorization|set-cookie|cookie|password|'''
    r'''passwd|secret|access_token|refresh_token|token|api[_-]?key|apikey|'''
    r'''admin[_-]?key|adminkey|invoice[_-]?key|invoicekey|inkey|challenge|'''
    r'''preimage|bolt11|recovery[_-]?codes|\busr\b)''';

final RegExp _otpauthPattern = RegExp(
  r'''otpauth://[^\s"'\)\],}]+''',
  caseSensitive: false,
);

// Handles bracketed lists such as `"recovery_codes": ["a", "b"]` or
// `recovery_codes: [a, b]` so every element is redacted, not only the first.
final RegExp _bracketedSecretPattern = RegExp(
  '(["\']?$_secretKeyPattern["\']?\\s*[:=]\\s*)'
  r'\[[^\]]*\]',
  caseSensitive: false,
);

final RegExp _quotedSecretPattern = RegExp(
  '(["\']?$_secretKeyPattern["\']?\\s*[:=]\\s*)'
  r'''("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')''',
  caseSensitive: false,
);

// Handles `key: value` and Dart's `Map.toString()` output
// (`{password: hunter2, adminkey: secret}`). The value stops at the next comma
// or closing brace so adjacent fields survive. Values that start with a quote
// are left to [_quotedSecretPattern], which already replaced them and must
// keep the surrounding JSON quotes intact.
// Known limitation: an unquoted `Map.toString()` password containing a comma
// is only redacted up to that comma.
final RegExp _mapSecretPattern = RegExp(
  '(["\']?$_secretKeyPattern["\']?\\s*:\\s*)'
  r'''(?!\s*["'])([^,}\r\n]+)''',
  caseSensitive: false,
);

// `key=value` forms (query strings, form bodies). The value runs to `&` or
// whitespace, so a password containing a comma is removed completely and the
// following parameter survives.
final RegExp _querySecretPattern = RegExp(
  '(["\']?$_secretKeyPattern["\']?\\s*=\\s*)'
  r'([^&\s]+)',
  caseSensitive: false,
);

/// Scrubs credentials embedded in a free-form string.
String redactText(String input) {
  if (input.isEmpty) return input;
  return input
      .replaceAll(_otpauthPattern, redactedPlaceholder)
      .replaceAllMapped(
        _bearerPattern,
        (m) => '${m.group(1)}$redactedPlaceholder',
      )
      .replaceAllMapped(
        _bracketedSecretPattern,
        (m) => '${m.group(1)}$redactedPlaceholder',
      )
      .replaceAllMapped(
        _quotedSecretPattern,
        (m) => '${m.group(1)}"$redactedPlaceholder"',
      )
      .replaceAllMapped(
        _mapSecretPattern,
        (m) => '${m.group(1)}$redactedPlaceholder',
      )
      .replaceAllMapped(
        _querySecretPattern,
        (m) => '${m.group(1)}$redactedPlaceholder',
      );
}
