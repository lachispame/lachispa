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
];

bool isSensitiveKey(String key) {
  final lower = key.toLowerCase();
  return _sensitiveKeyFragments.any(lower.contains);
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

final RegExp _quotedSecretPattern = RegExp(
  r'''(["']?(?:password|passwd|secret|access_token|refresh_token|token|api[_-]?key|admin[_-]?key|invoice[_-]?key|inkey|challenge|cookie)["']?\s*[:=]\s*)("[^"]*"|'[^']*')''',
  caseSensitive: false,
);

final RegExp _headerSecretPattern = RegExp(
  r'(x-api-key|authorization|cookie|set-cookie)\s*[:=]\s*[^,;\s]+',
  caseSensitive: false,
);

final RegExp _querySecretPattern = RegExp(
  r'((?:access_token|refresh_token|token|api_key|admin_key|invoice_key|password|cookie)=)[^&\s]+',
  caseSensitive: false,
);

/// Scrubs credentials embedded in a free-form string.
String redactText(String input) {
  if (input.isEmpty) return input;
  return input
      .replaceAllMapped(
        _bearerPattern,
        (m) => '${m.group(1)}$redactedPlaceholder',
      )
      .replaceAllMapped(
        _quotedSecretPattern,
        (m) => '${m.group(1)}"$redactedPlaceholder"',
      )
      .replaceAllMapped(
        _headerSecretPattern,
        (m) => '${m.group(1)}: $redactedPlaceholder',
      )
      .replaceAllMapped(
        _querySecretPattern,
        (m) => '${m.group(1)}$redactedPlaceholder',
      );
}
