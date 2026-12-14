import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/services/server_version_service.dart';

import '../helpers/fake_http_adapter.dart';

void main() {
  group('ServerVersionService.fetchVersion', () {
    test('sends the token to /api/v1/status and returns the version', () async {
      final adapter = FakeHttpClientAdapter(
        (_) => jsonResponse(200, {
          'server_time': 1763000000,
          'up_time': '1 day',
          'version': '1.7.1',
        }),
      );
      final service = ServerVersionService(dio: Dio()..httpClientAdapter = adapter);

      final version = await service.fetchVersion(
        serverUrl: 'https://lachispa.me',
        authToken: 'token-123',
      );

      expect(version, '1.7.1');
      expect(adapter.requests, hasLength(1));
      final request = adapter.requests.single;
      expect(request.path, 'https://lachispa.me/api/v1/status');
      expect(request.headers['Authorization'], 'Bearer token-123');
    });

    test('normalizes a bare host and trailing slashes', () async {
      final adapter = FakeHttpClientAdapter(
        (_) => jsonResponse(200, {'version': '1.7.1'}),
      );
      final service = ServerVersionService(dio: Dio()..httpClientAdapter = adapter);

      await service.fetchVersion(
        serverUrl: 'demo.lnbits.com///',
        authToken: 'token',
      );

      expect(adapter.requests.single.path, 'https://demo.lnbits.com/api/v1/status');
    });

    test('returns null for an explicit rejection instead of throwing', () async {
      final adapter = FakeHttpClientAdapter(
        (_) => jsonResponse(401, {'detail': 'Invalid access token.'}),
      );
      final service = ServerVersionService(dio: Dio()..httpClientAdapter = adapter);

      expect(
        await service.fetchVersion(
          serverUrl: 'https://lachispa.me',
          authToken: 'token',
        ),
        isNull,
      );
    });

    test('returns null for 5xx and for a malformed body', () async {
      final serverError = FakeHttpClientAdapter(
        (_) => jsonResponse(500, {'detail': 'boom'}),
      );
      final malformed = FakeHttpClientAdapter(
        (_) => ResponseBody.fromString(
          '<html>proxy error</html>',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.textPlainContentType],
          },
        ),
      );

      expect(
        await ServerVersionService(dio: Dio()..httpClientAdapter = serverError)
            .fetchVersion(serverUrl: 'https://lachispa.me', authToken: 't'),
        isNull,
      );
      expect(
        await ServerVersionService(dio: Dio()..httpClientAdapter = malformed)
            .fetchVersion(serverUrl: 'https://lachispa.me', authToken: 't'),
        isNull,
      );
    });

    test('returns null on transport failures', () async {
      final adapter = FakeHttpClientAdapter((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        );
      });
      final service = ServerVersionService(dio: Dio()..httpClientAdapter = adapter);

      expect(
        await service.fetchVersion(
          serverUrl: 'https://lachispa.me',
          authToken: 'token',
        ),
        isNull,
      );
    });

    test('does not call the server without a token', () async {
      final adapter = FakeHttpClientAdapter(
        (_) => jsonResponse(200, {'version': '1.7.1'}),
      );
      final service = ServerVersionService(dio: Dio()..httpClientAdapter = adapter);

      expect(
        await service.fetchVersion(
          serverUrl: 'https://lachispa.me',
          authToken: '',
        ),
        isNull,
      );
      expect(adapter.requests, isEmpty);
    });
  });

  group('ServerVersionService.sanitizeVersion', () {
    test('accepts a short version and trims whitespace', () {
      expect(ServerVersionService.sanitizeVersion(' 1.7.1 '), '1.7.1');
      expect(ServerVersionService.sanitizeVersion('1.7.1-rc.1'), '1.7.1-rc.1');
    });

    test('rejects non-strings, empty values, control characters and long text',
        () {
      expect(ServerVersionService.sanitizeVersion(null), isNull);
      expect(ServerVersionService.sanitizeVersion(171), isNull);
      expect(ServerVersionService.sanitizeVersion('   '), isNull);
      expect(ServerVersionService.sanitizeVersion('1.7.1\n1.8.0'), isNull);
      expect(
        ServerVersionService.sanitizeVersion('x' * 33),
        isNull,
      );
    });
  });
}
