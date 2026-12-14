import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_client.dart';
import 'package:lachispa/core/api/api_error.dart';
import 'package:lachispa/services/auth_service.dart';

/// Serves a fixed response and records the requests it receives.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.statusCode, this.body, {this.responseHeaders = const {}});

  final int statusCode;
  final Object? body;
  final Map<String, List<String>> responseHeaders;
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
        ...responseHeaders,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Mirrors the client AuthService builds in production.
({AuthService service, _FakeAdapter adapter}) _authServiceWith(
  int statusCode,
  Object? body, {
  Map<String, List<String>> headers = const {},
}) {
  final client = ApiClient(
    followRedirects: false,
    acceptRedirectsAsSuccess: true,
  );
  final adapter = _FakeAdapter(statusCode, body, responseHeaders: headers);
  client.dio.httpClientAdapter = adapter;
  return (service: AuthService(client: client), adapter: adapter);
}

void main() {
  group('AuthService.login', () {
    test('uses a single POST to /api/v1/auth and returns the real token',
        () async {
      final fixture = _authServiceWith(200, {
        'access_token': 'real-token',
        'user_id': 'user-1',
      });

      final result = await fixture.service.login(
        serverUrl: 'https://lnbits.test///',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isTrue);
      expect(result.token, 'real-token');
      expect(fixture.adapter.requests, hasLength(1));
      expect(fixture.adapter.requests.single.path, 'https://lnbits.test/api/v1/auth');
    });

    test('rejects a 3xx instead of creating a session', () async {
      final fixture = _authServiceWith(301, null);

      final result = await fixture.service.login(
        serverUrl: 'http://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.token, isNull);
      expect(result.apiError?.kind, ApiErrorKind.unknown);
      expect(result.apiError?.statusCode, 301);
    });

    test('maps an empty 200 body to LoginFailureReason.noToken', () async {
      final fixture = _authServiceWith(200, null);

      final result = await fixture.service.login(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.token, isNull);
      expect(result.failureReason, LoginFailureReason.noToken);
    });

    test('does not fabricate a token when the server returns none', () async {
      final fixture = _authServiceWith(200, {'user_id': 'user-1'});

      final result = await fixture.service.login(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.token, isNull);
      expect(result.failureReason, LoginFailureReason.noToken);
    });

    test('reports 2FA challenges instead of logging in', () async {
      final fixture = _authServiceWith(
        200,
        {
          'two_factor_required': true,
          'enrollment_required': false,
        },
        headers: {
          'set-cookie': [
            'two_factor_challenge=challenge-123; Path=/; HttpOnly',
          ],
        },
      );

      final result = await fixture.service.login(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.token, isNull);
      expect(result.requiresTwoFactor, isTrue);
      expect(result.enrollmentRequired, isFalse);
      expect(result.challengeToken, 'challenge-123');
      expect(result.error, isNull);
    });

    test('maps 401 to an authentication ApiError', () async {
      final fixture = _authServiceWith(
        401,
        {'detail': 'Invalid credentials.'},
      );

      final result = await fixture.service.login(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'wrong',
      );

      expect(result.isSuccess, isFalse);
      expect(result.apiError?.kind, ApiErrorKind.unauthenticated);
    });

    test('maps 429 to a rate-limit ApiError', () async {
      final fixture = _authServiceWith(429, {'detail': 'Too many attempts'});

      final result = await fixture.service.login(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.apiError?.kind, ApiErrorKind.rateLimited);
    });
  });

  group('AuthService.signup', () {
    test('does not fabricate a new_user_ token when signup returns none',
        () async {
      final fixture = _authServiceWith(200, {'id': 'user-1'});

      final result = await fixture.service.signup(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.token, isNull);
      expect(result.failureReason, LoginFailureReason.noToken);
    });

    test('reports 2FA required instead of fabricating a signup token',
        () async {
      final fixture = _authServiceWith(
        201,
        {
          'two_factor_required': true,
          'enrollment_required': true,
        },
        headers: {
          'set-cookie': [
            'two_factor_challenge=challenge-123; Path=/; HttpOnly',
          ],
        },
      );

      final result = await fixture.service.signup(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.token, isNull);
      expect(result.requiresTwoFactor, isTrue);
      expect(result.enrollmentRequired, isTrue);
      expect(result.challengeToken, 'challenge-123');
    });
  });
}
