import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';

/// Best-effort reader for the LNbits version reported by `GET /api/v1/status`.
///
/// Verified against LNbits v1.7.1 (`lnbits/core/views/api.py`): the endpoint
/// requires a valid account access token and always includes `version` in the
/// JSON body. It is auxiliary diagnostics only, so every failure (network,
/// timeout, 401/403, malformed body) resolves to `null` instead of throwing.
class ServerVersionService {
  final Dio _dio;

  /// [client] or [dio] lets tests inject a mocked HTTP client.
  ServerVersionService({ApiClient? client, Dio? dio})
      : _dio = dio ??
            (client ??
                    ApiClient(
                      connectTimeout: const Duration(seconds: 5),
                    ))
                .dio;

  static const String endpoint = '/api/v1/status';

  /// A real LNbits version is short (`1.7.1`). Anything longer is not a
  /// version and must not reach the UI.
  static const int maxVersionLength = 32;

  /// Returns the server version, or `null` when it cannot be determined.
  Future<String?> fetchVersion({
    required String serverUrl,
    required String authToken,
  }) async {
    final baseUrl = _normalizeBaseUrl(serverUrl);
    if (baseUrl.isEmpty || authToken.isEmpty) return null;

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '$baseUrl$endpoint',
        options: Options(
          headers: {'Authorization': 'Bearer $authToken'},
          // The version is informational: treat any status as "unknown"
          // instead of surfacing an API error to the caller, and never send
          // the token along a redirect.
          validateStatus: (_) => true,
          followRedirects: false,
        ),
      );
      if (response.statusCode != 200) {
        _debugVersionLog(
          'Version lookup failed for $baseUrl: HTTP ${response.statusCode}',
        );
        return null;
      }
      final version = sanitizeVersion(response.data?['version']);
      _debugVersionLog(
        version == null
            ? 'Version lookup failed for $baseUrl: no usable version'
            : 'Server $baseUrl runs LNbits $version',
      );
      return version;
    } catch (e) {
      _debugVersionLog('Version lookup failed for $baseUrl: ${e.runtimeType}');
      return null;
    }
  }

  /// Accepts only a short, single-line string; anything else is treated as
  /// unknown so a proxy page or a malformed body cannot inject text.
  static String? sanitizeVersion(Object? raw) {
    if (raw is! String) return null;
    final value = raw.trim();
    if (value.isEmpty || value.length > maxVersionLength) return null;
    if (RegExp(r'[\x00-\x1f\x7f]').hasMatch(value)) return null;
    return value;
  }

  static String _normalizeBaseUrl(String serverUrl) {
    var normalized = serverUrl.trim();
    if (normalized.isEmpty) return '';
    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      normalized = 'https://$normalized';
    }
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }
}

void _debugVersionLog(String message) {
  if (kDebugMode) {
    // ignore: avoid_print
    print('[SERVER_VERSION] $message');
  }
}
