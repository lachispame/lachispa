import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_error.dart';
import 'package:lachispa/services/auth_service.dart';

import '../helpers/fake_http_adapter.dart';

AuthService _serviceWith(Dio dio, FakeHttpClientAdapter adapter) {
  final service = AuthService(dio: dio);
  dio.httpClientAdapter = adapter;
  return service;
}

bool _hits(RequestOptions options, String suffix) {
  return options.path.endsWith(suffix);
}

void main() {
  group('AuthService signup fallback chain', () {
    test('403 account creation disabled returns immediately', () async {
      final dio = Dio();
      final adapter = FakeHttpClientAdapter((options) {
        if (_hits(options, '/api/v1/wallets')) {
          return jsonResponse(200, []);
        }
        if (_hits(options, '/api/v1/auth/register')) {
          return jsonResponse(403, {'detail': 'Account creation is disabled.'});
        }
        return jsonResponse(200, {'access_token': 'unexpected'});
      });
      final service = _serviceWith(dio, adapter);

      final result = await service.signup(
        serverUrl: 'https://lnbits.test',
        username: 'alice',
        password: 'secret',
      );

      expect(result.isSuccess, isFalse);
      expect(result.apiError?.kind, ApiErrorKind.registrationDisabled);
      expect(
        adapter.requests.where((request) => request.path.contains('/auth')),
        hasLength(1),
      );
    });

    test(
      '403 password registration disabled stays forbidden with detail',
      () async {
        const detail = "Register by 'Username and Password' not allowed.";
        final dio = Dio();
        final adapter = FakeHttpClientAdapter((options) {
          if (_hits(options, '/api/v1/wallets')) {
            return jsonResponse(200, []);
          }
          if (_hits(options, '/api/v1/auth/register')) {
            return jsonResponse(403, {'detail': detail});
          }
          return jsonResponse(200, {'access_token': 'unexpected'});
        });
        final service = _serviceWith(dio, adapter);

        final result = await service.signup(
          serverUrl: 'https://lnbits.test',
          username: 'alice',
          password: 'secret',
        );

        expect(result.isSuccess, isFalse);
        expect(result.apiError?.kind, ApiErrorKind.forbidden);
        expect(result.apiError?.detail, detail);
        expect(
          adapter.requests.where((request) => request.path.contains('/auth')),
          hasLength(1),
        );
      },
    );

    test(
      '400 from the canonical register endpoint returns immediately',
      () async {
        final dio = Dio();
        final adapter = FakeHttpClientAdapter((options) {
          if (_hits(options, '/api/v1/wallets')) {
            return jsonResponse(200, []);
          }
          if (_hits(options, '/api/v1/auth/register')) {
            return jsonResponse(400, {'detail': 'Username already exists.'});
          }
          return jsonResponse(200, {'access_token': 'unexpected'});
        });
        final service = _serviceWith(dio, adapter);

        final result = await service.signup(
          serverUrl: 'https://lnbits.test',
          username: 'alice',
          password: 'secret',
        );

        expect(result.isSuccess, isFalse);
        expect(result.apiError?.kind, ApiErrorKind.validation);
        expect(result.apiError?.detail, 'Username already exists.');
        expect(
          adapter.requests.where((request) => request.path.contains('/auth')),
          hasLength(1),
        );
      },
    );

    for (final statusCode in [404, 405]) {
      test(
        '$statusCode from the canonical register endpoint may fall back',
        () async {
          final dio = Dio();
          final adapter = FakeHttpClientAdapter((options) {
            if (_hits(options, '/api/v1/wallets')) {
              return jsonResponse(200, []);
            }
            if (_hits(options, '/api/v1/auth/register')) {
              return jsonResponse(statusCode, {'detail': 'Not Found'});
            }
            if (_hits(options, '/api/v1/auth/signup')) {
              return jsonResponse(200, {'access_token': 'legacy-token'});
            }
            return jsonResponse(404, {'detail': 'Not Found'});
          });
          final service = _serviceWith(dio, adapter);

          final result = await service.signup(
            serverUrl: 'https://lnbits.test',
            username: 'alice',
            password: 'secret',
          );

          expect(result.isSuccess, isTrue);
          expect(result.token, 'legacy-token');
          expect(
            adapter.requests.any((request) {
              return request.path.endsWith('/api/v1/auth/signup');
            }),
            isTrue,
          );
        },
      );
    }
  });
}
