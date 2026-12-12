import 'package:dio/dio.dart';

import 'redaction.dart';

/// Normalized classification of an LNbits API failure.
///
/// Every service maps transport errors through [ApiError.fromDio] so the UI can
/// react to a [kind] instead of parsing English strings.
enum ApiErrorKind {
  unauthenticated,
  forbidden,
  registrationDisabled,
  accountDisabled,
  walletKeyStale,
  rateLimited,
  validation,
  serverError,
  network,
  unknown,
}

class ApiError implements Exception {
  final ApiErrorKind kind;
  final int? statusCode;
  final String? detail;
  final String? endpoint;

  const ApiError(
    this.kind, {
    this.statusCode,
    this.detail,
    this.endpoint,
  });

  /// Classifies a request that completed with an HTTP [statusCode] and [body].
  ///
  /// [keyAuthenticated] must be true for endpoints called with a wallet key
  /// (`X-Api-Key`). Only a 404 whose detail says the wallet is gone means the
  /// key no longer resolves to a wallet (for example after a server-side key
  /// rotation); any other 404 (missing route, proxy HTML page) stays generic.
  factory ApiError.fromResponse(
    int? statusCode,
    Object? body, {
    String? endpoint,
    bool keyAuthenticated = false,
  }) {
    final detail = extractDetail(body);
    return ApiError(
      classify(statusCode, detail, keyAuthenticated: keyAuthenticated),
      statusCode: statusCode,
      detail: detail,
      endpoint: endpoint,
    );
  }

  factory ApiError.fromDio(
    DioException error, {
    String? endpoint,
    bool keyAuthenticated = false,
  }) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
        return ApiError(
          ApiErrorKind.network,
          endpoint: endpoint,
        );
      case DioExceptionType.badResponse:
        return ApiError.fromResponse(
          error.response?.statusCode,
          error.response?.data,
          endpoint: endpoint,
          keyAuthenticated: keyAuthenticated,
        );
      case DioExceptionType.cancel:
      case DioExceptionType.unknown:
        return ApiError(
          ApiErrorKind.unknown,
          endpoint: endpoint,
        );
    }
  }

  static ApiErrorKind classify(
    int? statusCode,
    String? detail, {
    bool keyAuthenticated = false,
  }) {
    final lower = detail?.toLowerCase() ?? '';

    if (statusCode == 401) {
      return ApiErrorKind.unauthenticated;
    }
    if (statusCode == 403) {
      if (lower.contains('account creation is disabled') ||
          lower.contains('registration is disabled') ||
          lower.contains('allow_new_accounts')) {
        return ApiErrorKind.registrationDisabled;
      }
      if (lower.contains('account access is disabled') ||
          lower.contains('account is disabled') ||
          lower.contains('user not allowed')) {
        return ApiErrorKind.accountDisabled;
      }
      return ApiErrorKind.forbidden;
    }
    if (statusCode == 404) {
      if (keyAuthenticated && lower.contains('wallet not found')) {
        return ApiErrorKind.walletKeyStale;
      }
      return ApiErrorKind.unknown;
    }
    if (statusCode == 429) {
      return ApiErrorKind.rateLimited;
    }
    if (statusCode == 422 || statusCode == 400) {
      return ApiErrorKind.validation;
    }
    if (statusCode != null && statusCode >= 500) {
      return ApiErrorKind.serverError;
    }
    return ApiErrorKind.unknown;
  }

  /// Maximum length kept from a server detail, so a stray HTML page or a very
  /// long proxy body cannot flood the UI or the logs.
  static const int maxDetailLength = 300;

  /// Cleans a raw detail: rejects HTML error pages, redacts credentials and
  /// caps its length.
  static String? _cleanDetail(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    // Proxies and captive portals answer with an HTML page; it is not a
    // user-facing message and must not be shown or logged.
    if (trimmed.startsWith('<')) return null;
    // Redact before truncating: cutting a quoted value first would leave an
    // unmatched fragment that `redactText` can no longer recognise.
    final safe = redactText(trimmed);
    if (safe.length <= maxDetailLength) return safe;
    return '${safe.substring(0, maxDetailLength)}…';
  }

  /// Extracts the human-readable part of an LNbits error body.
  ///
  /// Handles plain strings, `{detail|message|error}`, and FastAPI validation
  /// lists (`detail: [{loc, msg, type}]`).
  static String? extractDetail(Object? body) {
    if (body == null) return null;
    if (body is String) {
      return _cleanDetail(body);
    }
    if (body is Map) {
      final value = body['detail'] ?? body['message'] ?? body['error'];
      if (value is String) {
        return _cleanDetail(value);
      }
      if (value is List) {
        final messages = value
            .whereType<Map>()
            .map((item) => item['msg'])
            .whereType<String>()
            .toList();
        if (messages.isNotEmpty) return _cleanDetail(messages.join('; '));
      }
    }
    return null;
  }

  /// True when the server explicitly rejected the session/credentials.
  ///
  /// Transient failures (`network`, `serverError`) and `forbidden` (the account
  /// is valid but lacks permission for this operation) are deliberately
  /// excluded so callers do not log the user out on a timeout, a 5xx or a
  /// permission error.
  bool get isAuthRejection =>
      kind == ApiErrorKind.unauthenticated ||
      kind == ApiErrorKind.accountDisabled;

  /// English fallback used when no localized string is available.
  String get fallbackMessage {
    switch (kind) {
      case ApiErrorKind.unauthenticated:
        return 'Invalid credentials';
      case ApiErrorKind.forbidden:
        return 'You do not have permission for this operation';
      case ApiErrorKind.registrationDisabled:
        return 'This server does not allow public registration';
      case ApiErrorKind.accountDisabled:
        return 'This account is disabled on the server';
      case ApiErrorKind.walletKeyStale:
        return 'Your wallet key is no longer valid. Reload the wallet.';
      case ApiErrorKind.rateLimited:
        return 'Too many attempts. Wait a moment and try again.';
      case ApiErrorKind.validation:
        return 'The server rejected the submitted data';
      case ApiErrorKind.serverError:
        return 'The server is unavailable right now';
      case ApiErrorKind.network:
        return 'Cannot reach the server. Check your connection.';
      case ApiErrorKind.unknown:
        return 'Unexpected server error';
    }
  }

  /// Log-safe description: never includes headers or bodies.
  @override
  String toString() {
    final status = statusCode == null ? '' : ', status=$statusCode';
    final where = endpoint == null ? '' : ', endpoint=$endpoint';
    final safeDetail = detail == null ? '' : ', detail=${redactText(detail!)}';
    return 'ApiError(${kind.name}$status$where$safeDetail)';
  }
}
