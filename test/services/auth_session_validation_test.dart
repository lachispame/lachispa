import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_client.dart';
import 'package:lachispa/services/auth_service.dart';

/// Serves a fixed response and records the requests it receives.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.statusCode, this.body);

  final int statusCode;
  final Object? body;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Fails the request the way a timeout or an offline device does.
class _FailingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionTimeout,
    );
  }

  @override
  void close({bool force = false}) {}
}

({AuthService service, _FakeAdapter adapter}) _serviceWith(
  int statusCode,
  Object? body,
) {
  final client = ApiClient(
    followRedirects: false,
    acceptRedirectsAsSuccess: true,
  );
  final adapter = _FakeAdapter(statusCode, body);
  client.dio.httpClientAdapter = adapter;
  return (service: AuthService(client: client), adapter: adapter);
}

AuthService _serviceWithAdapter(HttpClientAdapter adapter) {
  final client = ApiClient(
    followRedirects: false,
    acceptRedirectsAsSuccess: true,
  );
  client.dio.httpClientAdapter = adapter;
  return AuthService(client: client);
}

void main() {
  group('AuthService.validateSession', () {
    test('200 keeps the session', () async {
      final fixture = _serviceWith(200, {'user_id': 'user-1'});

      final result = await fixture.service.validateSession(
        'token',
        'https://lnbits.test',
      );

      expect(result.isValid, isTrue);
      expect(result.isRejected, isFalse);
      expect(
        fixture.adapter.requests.single.headers['Authorization'],
        'Bearer token',
      );
    });

    // `acceptRedirectsAsSuccess` means a 3xx does not throw; it is not proof
    // that the token is still accepted.
    for (final status in [301, 302, 307, 308]) {
      test('$status is unreachable, not valid', () async {
        final fixture = _serviceWith(status, null);

        final result = await fixture.service.validateSession(
          'token',
          'https://lnbits.test',
        );

        expect(result.isValid, isFalse);
        expect(result.isRejected, isFalse);
      });
    }

    test('401 rejects the session as revoked', () async {
      final fixture = _serviceWith(401, {'detail': 'Unauthorized'});

      final result = await fixture.service.validateSession(
        'token',
        'https://lnbits.test',
      );

      expect(result.isRejected, isTrue);
      expect(result.endReason, SessionEndReason.tokenRevoked);
    });

    test('403 with a disabled account is a distinct reason', () async {
      final fixture = _serviceWith(
        403,
        {'detail': 'Account access is disabled.'},
      );

      final result = await fixture.service.validateSession(
        'token',
        'https://lnbits.test',
      );

      expect(result.isRejected, isTrue);
      expect(result.endReason, SessionEndReason.accountDisabled);
    });

    test('403 without a disabled account keeps the local session', () async {
      // A generic 403 (for example a Cloudflare/WAF block) is not an explicit
      // auth rejection (`ApiError.isAuthRejection` is false).
      final fixture = _serviceWith(403, {'detail': 'Forbidden'});

      final result = await fixture.service.validateSession(
        'token',
        'https://lnbits.test',
      );

      expect(result.isValid, isFalse);
      expect(result.isRejected, isFalse);
    });

    test('422 does not reject the session', () async {
      // `GET /api/v1/auth` has no parameters to validate, so a 422 comes from a
      // proxy or a malformed request, not from a rejected session credential.
      final fixture = _serviceWith(422, {'detail': 'Invalid token'});

      final result = await fixture.service.validateSession(
        'token',
        'https://lnbits.test',
      );

      expect(result.isValid, isFalse);
      expect(result.isRejected, isFalse);
    });

    // Temporary failures must never log the user out: the token may be fine.
    for (final status in [400, 404, 405, 408, 429, 500, 502, 503, 520]) {
      test('$status keeps the local session', () async {
        final fixture = _serviceWith(status, {'detail': 'Temporary'});

        final result = await fixture.service.validateSession(
          'token',
          'https://lnbits.test',
        );

        expect(result.isValid, isFalse);
        expect(result.isRejected, isFalse);
      });
    }

    test('a timeout keeps the local session', () async {
      final service = _serviceWithAdapter(_FailingAdapter());

      final result = await service.validateSession(
        'token',
        'https://lnbits.test',
      );

      expect(result.isValid, isFalse);
      expect(result.isRejected, isFalse);
    });
  });
}
