import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_client.dart';
import 'package:lachispa/core/api/api_error.dart';
import 'package:lachispa/services/auth_service.dart';

class _FakeTwoFactorAdapter implements HttpClientAdapter {
  _FakeTwoFactorAdapter(
    this.statusCode,
    this.body, {
    this.headers = const {},
    this.throwError,
  });

  final int statusCode;
  final Object? body;
  final Map<String, List<String>> headers;
  final Object? throwError;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (throwError != null) {
      throw throwError!;
    }
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

({AuthService service, _FakeTwoFactorAdapter adapter}) _authServiceWith(
  int statusCode,
  Object? body, {
  Map<String, List<String>> headers = const {},
  Object? throwError,
}) {
  final client = ApiClient(
    followRedirects: false,
    acceptRedirectsAsSuccess: true,
  );
  final adapter = _FakeTwoFactorAdapter(
    statusCode,
    body,
    headers: headers,
    throwError: throwError,
  );
  client.dio.httpClientAdapter = adapter;
  return (service: AuthService(client: client), adapter: adapter);
}

void main() {
  group('extractTwoFactorChallengeToken', () {
    test('returns null without headers', () {
      expect(extractTwoFactorChallengeToken(null), isNull);
      expect(extractTwoFactorChallengeToken([]), isNull);
    });

    test('reads the challenge cookie value', () {
      final token = extractTwoFactorChallengeToken([
        'two_factor_challenge=abc.def.ghi; HttpOnly; Path=/; SameSite=lax',
      ]);
      expect(token, 'abc.def.ghi');
    });

    test('ignores unrelated cookies and finds the challenge', () {
      final token = extractTwoFactorChallengeToken([
        'cookie_access_token=other; Path=/',
        'two_factor_challenge=challenge-value; Max-Age=300',
      ]);
      expect(token, 'challenge-value');
    });

    test('handles folded cookie headers', () {
      final token = extractTwoFactorChallengeToken([
        'foo=bar; Path=/, two_factor_challenge=folded; Max-Age=300',
      ]);
      expect(token, 'folded');
    });
  });

  group('AuthService 2FA login and signup', () {
    test('login returns twoFactorChallengeMissing when cookie is absent',
        () async {
      final fixture = _authServiceWith(200, {
        'two_factor_required': true,
        'enrollment_required': false,
      });

      final result = await fixture.service.login(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.requiresTwoFactor, isFalse);
      expect(
        result.failureReason,
        LoginFailureReason.twoFactorChallengeMissing,
      );
    });

    test('signup enters 2FA enrollment flow without fabricating a token',
        () async {
      final fixture = _authServiceWith(
        200,
        {
          'two_factor_required': true,
          'enrollment_required': true,
        },
        headers: {
          'set-cookie': [
            'two_factor_challenge=signup-challenge; HttpOnly; Path=/',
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
      expect(result.challengeToken, 'signup-challenge');
    });
  });

  group('AuthService.verifyTwoFactor', () {
    test('verifies a 6-digit TOTP code and prefers access_token over admin_key',
        () async {
      final fixture = _authServiceWith(200, {
        'admin_key': 'wallet-admin-key',
        'access_token': 'real-jwt-token',
        'user_id': 'user-1',
      });

      final result = await fixture.service.verifyTwoFactor(
        challengeToken: 'challenge-123',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        code: '123456',
      );

      expect(result.isSuccess, isTrue);
      expect(result.token, 'real-jwt-token');
      expect(
        fixture.adapter.requests.single.path,
        'https://lnbits.test/api/v1/auth/2fa/verify',
      );
      expect(
        fixture.adapter.requests.single.headers['Authorization'],
        'Bearer challenge-123',
      );
    });

    test('verifies a recovery code longer than 6 characters', () async {
      final fixture = _authServiceWith(200, {
        'access_token': 'jwt-from-recovery',
        'user_id': 'user-1',
      });

      final result = await fixture.service.verifyTwoFactor(
        challengeToken: 'challenge-123',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        code: 'ABCD-EFGH-1234-5678',
      );

      expect(result.isSuccess, isTrue);
      expect(result.token, 'jwt-from-recovery');
      expect(fixture.adapter.requests.single.data, {
        'code': 'ABCD-EFGH-1234-5678',
      });
    });

    test('classifies 401 invalid code as twoFactorInvalidCode', () async {
      final fixture = _authServiceWith(401, {
        'detail': 'Invalid or already used code.',
      });

      final result = await fixture.service.verifyTwoFactor(
        challengeToken: 'challenge-123',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        code: '000000',
      );

      expect(result.isSuccess, isFalse);
      expect(result.apiError?.kind, ApiErrorKind.unauthenticated);
      expect(result.failureReason, LoginFailureReason.twoFactorInvalidCode);
    });

    test('classifies 401 expired challenge as twoFactorChallengeExpired',
        () async {
      final fixture = _authServiceWith(401, {
        'detail': 'Verification expired. Please log in again.',
      });

      final result = await fixture.service.verifyTwoFactor(
        challengeToken: 'challenge-123',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        code: '123456',
      );

      expect(result.isSuccess, isFalse);
      expect(
        result.failureReason,
        LoginFailureReason.twoFactorChallengeExpired,
      );
    });

    test('classifies 401 security changed as twoFactorChallengeExpired',
        () async {
      final fixture = _authServiceWith(401, {
        'detail': 'Account security changed. Please log in again.',
      });

      final result = await fixture.service.verifyTwoFactor(
        challengeToken: 'challenge-123',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        code: '123456',
      );

      expect(result.isSuccess, isFalse);
      expect(
        result.failureReason,
        LoginFailureReason.twoFactorChallengeExpired,
      );
    });

    test('rejects 3xx redirect responses instead of creating a session',
        () async {
      final fixture = _authServiceWith(302, null);

      final result = await fixture.service.verifyTwoFactor(
        challengeToken: 'challenge-123',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        code: '123456',
      );

      expect(result.isSuccess, isFalse);
      expect(result.token, isNull);
      expect(result.apiError?.kind, ApiErrorKind.unknown);
      expect(result.apiError?.statusCode, 302);
    });

    test('enrollment confirmation calls /2fa/confirm and returns recovery codes',
        () async {
      final fixture = _authServiceWith(200, {
        'access_token': 'jwt-after-enroll',
        'user_id': 'user-1',
        'recovery_codes': ['CODE-1111', 'CODE-2222'],
      });

      final result = await fixture.service.verifyTwoFactor(
        challengeToken: 'challenge-123',
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        code: '654321',
        enroll: true,
      );

      expect(result.isSuccess, isTrue);
      expect(result.token, 'jwt-after-enroll');
      expect(result.recoveryCodes, ['CODE-1111', 'CODE-2222']);
      expect(
        fixture.adapter.requests.single.path,
        'https://lnbits.test/api/v1/auth/2fa/confirm',
      );
    });
  });

  group('AuthService.beginTwoFactorEnrollment', () {
    test('returns TwoFactorSetup on 200', () async {
      final fixture = _authServiceWith(200, {
        'secret': 'JBSWY3DPEHPK3PXP',
        'uri': 'otpauth://totp/LNbits:alice?secret=JBSWY3DPEHPK3PXP',
      });

      final result = await fixture.service.beginTwoFactorEnrollment(
        'challenge-123',
        'https://lnbits.test',
      );

      expect(result.challengeExpired, isFalse);
      expect(result.setup, isNotNull);
      expect(result.setup!.secret, 'JBSWY3DPEHPK3PXP');
      expect(result.setup!.uri, startsWith('otpauth://totp/'));
    });

    test('returns challengeExpired on 401', () async {
      final fixture = _authServiceWith(401, {
        'detail': 'Verification expired. Please log in again.',
      });

      final result = await fixture.service.beginTwoFactorEnrollment(
        'challenge-123',
        'https://lnbits.test',
      );

      expect(result.setup, isNull);
      expect(result.challengeExpired, isTrue);
    });

    test('returns failed on 3xx redirect', () async {
      final fixture = _authServiceWith(302, {
        'secret': 'ignored',
        'uri': 'ignored',
      });

      final result = await fixture.service.beginTwoFactorEnrollment(
        'challenge-123',
        'https://lnbits.test',
      );

      expect(result.setup, isNull);
      expect(result.challengeExpired, isFalse);
    });

    test('returns failed instead of throwing on non-DioException error',
        () async {
      final fixture = _authServiceWith(
        200,
        null,
        throwError: StateError('boom'),
      );

      final result = await fixture.service.beginTwoFactorEnrollment(
        'challenge-123',
        'https://lnbits.test',
      );

      expect(result.setup, isNull);
      expect(result.challengeExpired, isFalse);
    });
  });

  group('AuthService.acknowledgeRecoveryCodes', () {
    test('returns ok on 200', () async {
      final fixture = _authServiceWith(200, {'ok': true});

      final result = await fixture.service.acknowledgeRecoveryCodes(
        'real-jwt',
        'https://lnbits.test',
      );

      expect(result, RecoveryAckResult.ok);
    });

    test('returns authRejected on 401 recent-auth expiry', () async {
      final fixture = _authServiceWith(401, {'detail': 'Recent auth required'});

      final result = await fixture.service.acknowledgeRecoveryCodes(
        'real-jwt',
        'https://lnbits.test',
      );

      expect(result, RecoveryAckResult.authRejected);
    });

    test('returns failed on server error', () async {
      final fixture = _authServiceWith(500, {'detail': 'Server error'});

      final result = await fixture.service.acknowledgeRecoveryCodes(
        'real-jwt',
        'https://lnbits.test',
      );

      expect(result, RecoveryAckResult.failed);
    });
  });
}
