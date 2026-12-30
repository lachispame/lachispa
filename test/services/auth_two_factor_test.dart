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

  group('AuthService.getTwoFactorStatus', () {
    test('parses 200 status payload', () async {
      final fixture = _authServiceWith(200, {
        'available': true,
        'mandatory': false,
        'enrolled': true,
        'challenge': false,
        'recovery_remaining': 8,
        'recovery_saved': true,
        'verification_required': true,
      });

      final result = await fixture.service.getTwoFactorStatus(
        'session-jwt',
        'https://lnbits.test',
      );

      expect(result.outcome, TwoFactorStatusOutcome.loaded);
      expect(result.status!.available, isTrue);
      expect(result.status!.mandatory, isFalse);
      expect(result.status!.enrolled, isTrue);
      expect(result.status!.recoveryRemaining, 8);
      expect(result.status!.recoverySaved, isTrue);
      expect(result.status!.verificationRequired, isTrue);
      expect(
        fixture.adapter.requests.single.headers['Authorization'],
        'Bearer session-jwt',
      );
    });

    test('returns unsupported on 404 (LNbits 1.6.x)', () async {
      final fixture = _authServiceWith(404, {'detail': 'Not Found'});

      final result = await fixture.service.getTwoFactorStatus(
        'session-jwt',
        'https://lnbits.test',
      );

      expect(result.outcome, TwoFactorStatusOutcome.unsupported);
    });

    test('returns authRejected on 401', () async {
      final fixture = _authServiceWith(401, {'detail': 'Please log in again.'});

      final result = await fixture.service.getTwoFactorStatus(
        'session-jwt',
        'https://lnbits.test',
      );

      expect(result.outcome, TwoFactorStatusOutcome.authRejected);
    });
  });

  group('AuthService.beginAuthenticatedTwoFactorSetup', () {
    test('returns setup on 200', () async {
      final fixture = _authServiceWith(200, {
        'secret': 'JBSWY3DPEHPK3PXP',
        'uri': 'otpauth://totp/LNbits:alice?secret=JBSWY3DPEHPK3PXP',
      });

      final result = await fixture.service.beginAuthenticatedTwoFactorSetup(
        'fresh-jwt',
        'https://lnbits.test',
      );

      expect(result.setup, isNotNull);
      expect(result.setup!.secret, 'JBSWY3DPEHPK3PXP');
      expect(result.recentLoginRequired, isFalse);
    });

    test('returns recentLoginRequired on 401 with token-expired header',
        () async {
      final fixture = _authServiceWith(
        401,
        {'detail': 'Please log in again before changing account security.'},
        headers: {
          'token-expired': ['true'],
        },
      );

      final result = await fixture.service.beginAuthenticatedTwoFactorSetup(
        'stale-jwt',
        'https://lnbits.test',
      );

      expect(result.recentLoginRequired, isTrue);
      expect(result.setup, isNull);
    });

    test('returns alreadyEnrolled on 409', () async {
      final fixture = _authServiceWith(
        409,
        {'detail': 'An authenticator is already enrolled.'},
      );

      final result = await fixture.service.beginAuthenticatedTwoFactorSetup(
        'fresh-jwt',
        'https://lnbits.test',
      );

      expect(result.alreadyEnrolled, isTrue);
    });

    test('returns disabled on 403 when 2FA is disabled', () async {
      final fixture = _authServiceWith(
        403,
        {'detail': 'Two factor authentication is disabled.'},
      );

      final result = await fixture.service.beginAuthenticatedTwoFactorSetup(
        'fresh-jwt',
        'https://lnbits.test',
      );

      expect(result.disabled, isTrue);
    });
  });

  group('AuthService.confirmAuthenticatedTwoFactor', () {
    test('returns rotated access_token and recovery codes on 200', () async {
      final fixture = _authServiceWith(200, {
        'access_token': 'rotated-jwt',
        'token_type': 'bearer',
        'recovery_codes': ['code-1', 'code-2'],
      });

      final result = await fixture.service.confirmAuthenticatedTwoFactor(
        token: 'fresh-jwt',
        serverUrl: 'https://lnbits.test',
        code: '123456',
      );

      expect(result.outcome, TwoFactorConfirmOutcome.success);
      expect(result.token, 'rotated-jwt');
      expect(result.recoveryCodes, ['code-1', 'code-2']);
    });

    test('returns noToken when 200 response omits access_token', () async {
      final fixture = _authServiceWith(200, {'recovery_codes': ['code-1']});

      final result = await fixture.service.confirmAuthenticatedTwoFactor(
        token: 'fresh-jwt',
        serverUrl: 'https://lnbits.test',
        code: '123456',
      );

      expect(result.outcome, TwoFactorConfirmOutcome.noToken);
    });

    test('distinguishes invalid code from recentLoginRequired on 401',
        () async {
      final invalidFixture = _authServiceWith(
        401,
        {'detail': 'Invalid or already used code.'},
      );
      final invalidResult =
          await invalidFixture.service.confirmAuthenticatedTwoFactor(
        token: 'fresh-jwt',
        serverUrl: 'https://lnbits.test',
        code: '000000',
      );
      expect(invalidResult.outcome, TwoFactorConfirmOutcome.invalidCode);

      final expiredFixture = _authServiceWith(
        401,
        {'detail': 'Please log in again before changing account security.'},
        headers: {
          'token-expired': ['true'],
        },
      );
      final expiredResult =
          await expiredFixture.service.confirmAuthenticatedTwoFactor(
        token: 'stale-jwt',
        serverUrl: 'https://lnbits.test',
        code: '123456',
      );
      expect(
        expiredResult.outcome,
        TwoFactorConfirmOutcome.recentLoginRequired,
      );

      final securityChangedFixture = _authServiceWith(
        401,
        {'detail': 'Account security changed. Please log in again.'},
      );
      final securityChangedResult =
          await securityChangedFixture.service.confirmAuthenticatedTwoFactor(
        token: 'stale-jwt',
        serverUrl: 'https://lnbits.test',
        code: '123456',
      );
      expect(
        securityChangedResult.outcome,
        TwoFactorConfirmOutcome.sessionExpired,
      );
    });

    test('returns rateLimited on 429', () async {
      final fixture = _authServiceWith(
        429,
        {'detail': 'Too many codes. Try again later.'},
      );

      final result = await fixture.service.confirmAuthenticatedTwoFactor(
        token: 'fresh-jwt',
        serverUrl: 'https://lnbits.test',
        code: '123456',
      );

      expect(result.outcome, TwoFactorConfirmOutcome.rateLimited);
    });
  });

  group('AuthService.regenerateTwoFactorRecoveryCodes', () {
    test('returns recovery codes on 200', () async {
      final fixture = _authServiceWith(200, {
        'recovery_codes': ['new-1', 'new-2'],
      });

      final result = await fixture.service.regenerateTwoFactorRecoveryCodes(
        'fresh-jwt',
        'https://lnbits.test',
      );

      expect(result.outcome, TwoFactorRecoveryCodesOutcome.success);
      expect(result.recoveryCodes, ['new-1', 'new-2']);
    });

    test('returns recentLoginRequired on 401 fresh verification error',
        () async {
      final fixture = _authServiceWith(
        401,
        {'detail': 'Fresh two factor verification required.'},
      );

      final result = await fixture.service.regenerateTwoFactorRecoveryCodes(
        'stale-jwt',
        'https://lnbits.test',
      );

      expect(
        result.outcome,
        TwoFactorRecoveryCodesOutcome.recentLoginRequired,
      );
    });
  });

  group('AuthService.disableTwoFactor', () {
    test('returns rotated access_token on 200', () async {
      final fixture = _authServiceWith(200, {
        'access_token': 'post-disable-jwt',
        'token_type': 'bearer',
      });

      final result = await fixture.service.disableTwoFactor(
        'fresh-jwt',
        'https://lnbits.test',
      );

      expect(result.outcome, TwoFactorDisableOutcome.success);
      expect(result.token, 'post-disable-jwt');
    });

    test('returns mandatory on 403', () async {
      final fixture = _authServiceWith(
        403,
        {'detail': 'Two factor authentication is mandatory.'},
      );

      final result = await fixture.service.disableTwoFactor(
        'fresh-jwt',
        'https://lnbits.test',
      );

      expect(result.outcome, TwoFactorDisableOutcome.mandatory);
    });

    test('returns noToken when 200 omits access_token', () async {
      final fixture = _authServiceWith(200, {'status': 'ok'});

      final result = await fixture.service.disableTwoFactor(
        'fresh-jwt',
        'https://lnbits.test',
      );

      expect(result.outcome, TwoFactorDisableOutcome.noToken);
    });
  });
}
