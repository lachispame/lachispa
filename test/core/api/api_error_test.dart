import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_error.dart';

DioException _badResponse(int statusCode, Object? body) {
  final options = RequestOptions(path: '/api/v1/wallet');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<Object?>(
      requestOptions: options,
      statusCode: statusCode,
      data: body,
    ),
  );
}

void main() {
  group('ApiError.fromDio status mapping', () {
    test('401 is unauthenticated', () {
      final error = ApiError.fromDio(_badResponse(401, {'detail': 'nope'}));
      expect(error.kind, ApiErrorKind.unauthenticated);
      expect(error.statusCode, 401);
      expect(error.fallbackMessage, 'Invalid credentials');
    });

    test('403 registration disabled uses the server detail', () {
      final error = ApiError.fromDio(
        _badResponse(403, {'detail': 'Account creation is disabled.'}),
      );
      expect(error.kind, ApiErrorKind.registrationDisabled);
      expect(error.detail, 'Account creation is disabled.');
    });

    test('403 account disabled is distinct from registration disabled', () {
      final error = ApiError.fromDio(
        _badResponse(403, {'detail': 'Account access is disabled.'}),
      );
      expect(error.kind, ApiErrorKind.accountDisabled);
    });

    test('403 user not allowed is accountDisabled', () {
      final error = ApiError.fromDio(
        _badResponse(403, {'detail': 'User not allowed.'}),
      );
      expect(error.kind, ApiErrorKind.accountDisabled);
      expect(error.detail, 'User not allowed.');
    });

    test('403 register-by-password disabled stays forbidden with its detail',
        () {
      const detail = "Register by 'Username and Password' not allowed.";
      final error = ApiError.fromDio(
        _badResponse(403, {'detail': detail}),
      );
      expect(error.kind, ApiErrorKind.forbidden);
      expect(error.detail, detail);
    });

    test('generic 403 is forbidden', () {
      final error = ApiError.fromDio(_badResponse(403, {'detail': 'no'}));
      expect(error.kind, ApiErrorKind.forbidden);
    });

    test('404 on a key-authenticated endpoint means stale wallet key', () {
      final error = ApiError.fromDio(
        _badResponse(404, {'detail': 'Wallet not found.'}),
        keyAuthenticated: true,
      );
      expect(error.kind, ApiErrorKind.walletKeyStale);
    });

    test('404 outside a key endpoint is not a stale key', () {
      final error = ApiError.fromDio(_badResponse(404, null));
      expect(error.kind, ApiErrorKind.unknown);
    });

    test('404 on a key endpoint with an unrelated detail is not a stale key',
        () {
      final error = ApiError.fromDio(
        _badResponse(404, {'detail': 'Not Found'}),
        keyAuthenticated: true,
      );
      expect(error.kind, ApiErrorKind.unknown);
    });

    test('404 key endpoint matches the wallet-not-found detail', () {
      final error = ApiError.fromDio(
        _badResponse(404, {'detail': 'WALLET NOT FOUND.'}),
        keyAuthenticated: true,
      );
      expect(error.kind, ApiErrorKind.walletKeyStale);
    });

    test('422 is validation and joins FastAPI messages', () {
      final error = ApiError.fromDio(
        _badResponse(422, {
          'detail': [
            {'loc': ['body', 'username'], 'msg': 'field required', 'type': 'x'},
            {'loc': ['body', 'password'], 'msg': 'too short', 'type': 'y'},
          ],
        }),
      );
      expect(error.kind, ApiErrorKind.validation);
      expect(error.detail, 'field required; too short');
    });

    test('400 is validation', () {
      expect(
        ApiError.fromDio(_badResponse(400, 'bad request')).kind,
        ApiErrorKind.validation,
      );
    });

    test('429 is rateLimited', () {
      expect(
        ApiError.fromDio(_badResponse(429, {'detail': 'slow down'})).kind,
        ApiErrorKind.rateLimited,
      );
    });

    test('5xx is serverError', () {
      expect(
        ApiError.fromDio(_badResponse(500, null)).kind,
        ApiErrorKind.serverError,
      );
      expect(
        ApiError.fromDio(_badResponse(520, null)).kind,
        ApiErrorKind.serverError,
      );
    });
  });

  group('ApiError.fromDio transport mapping', () {
    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.connectionError,
    ]) {
      test('$type is network', () {
        final error = ApiError.fromDio(
          DioException(
            requestOptions: RequestOptions(path: '/api/v1/wallet'),
            type: type,
          ),
        );
        expect(error.kind, ApiErrorKind.network);
      });
    }
  });

  group('ApiError.fromResponse', () {
    test('reads a plain string body as detail', () {
      final error = ApiError.fromResponse(401, 'Unauthorized');
      expect(error.kind, ApiErrorKind.unauthenticated);
      expect(error.detail, 'Unauthorized');
    });

    test('malformed bodies do not throw and leave detail empty', () {
      expect(ApiError.extractDetail({'detail': [1, 2, 3]}), isNull);
      expect(ApiError.extractDetail(42), isNull);
      expect(ApiError.extractDetail(null), isNull);
    });

    test('HTML error pages are discarded', () {
      expect(
        ApiError.extractDetail('<!DOCTYPE html><html>502</html>'),
        isNull,
      );
      expect(
        ApiError.extractDetail({'detail': '<html>Bad gateway</html>'}),
        isNull,
      );
    });

    test('long details are truncated', () {
      final detail = ApiError.extractDetail('x' * 1000);
      expect(detail, isNotNull);
      expect(detail!.length, lessThanOrEqualTo(ApiError.maxDetailLength + 1));
    });

    test('credentials are redacted before truncation', () {
      final detail = ApiError.extractDetail('password: "secretvalue"');

      expect(detail, isNot(contains('secretvalue')));
      expect(detail, contains('<redacted>'));
    });

    test('a long credential detail keeps no fragment after truncation', () {
      final detail = ApiError.extractDetail(
        '${'x' * 290} password: "secretvalue"',
      );

      expect(detail, isNotNull);
      expect(detail, isNot(contains('secretvalue')));
      expect(detail, isNot(contains('secretva')));
    });
  });

  group('ApiError safety', () {
    test('isAuthRejection excludes transient failures', () {
      expect(
        ApiError(ApiErrorKind.unauthenticated).isAuthRejection,
        isTrue,
      );
      expect(ApiError(ApiErrorKind.network).isAuthRejection, isFalse);
      expect(ApiError(ApiErrorKind.serverError).isAuthRejection, isFalse);
      expect(ApiError(ApiErrorKind.forbidden).isAuthRejection, isFalse);
    });

    test('toString redacts credential-like detail', () {
      final error = ApiError.fromResponse(
        422,
        {'detail': 'password=hunter2'},
        endpoint: '/api/v1/auth',
      );
      expect(error.toString(), isNot(contains('hunter2')));
      expect(error.toString(), contains('<redacted>'));
    });
  });
}
