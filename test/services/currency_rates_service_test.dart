import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/services/currency_rates_service.dart';

typedef _Handler = ({int statusCode, Object? body}) Function(
  RequestOptions options,
);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final _Handler _handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final res = _handler(options);
    return ResponseBody.fromString(
      res.body == null ? '' : jsonEncode(res.body),
      res.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

({CurrencyRatesService service, _FakeAdapter adapter}) _serviceWith(
  _Handler handler,
) {
  final dio = Dio();
  final adapter = _FakeAdapter(handler);
  dio.httpClientAdapter = adapter;
  return (service: CurrencyRatesService(dio: dio), adapter: adapter);
}

void main() {
  group('CurrencyRatesService core /api/v1/conversion (#194)', () {
    test(
        'getExchangeRates resolves CUP and USD via POST /api/v1/conversion even when /lnurlp/api/v1/rate returns 404',
        () async {
      final fixture = _serviceWith((options) {
        if (options.method == 'POST' &&
            options.path == 'https://lachispa.me/api/v1/conversion') {
          final body = options.data as Map<String, dynamic>;
          expect(body['from_'], 'sat');
          expect(body['amount'], 100000000);
          final to = body['to'] as String;
          if (to == 'CUP') {
            return (
              statusCode: 200,
              body: {'BTC': 1.0, 'sats': 100000000, 'CUP': 47111977.5},
            );
          }
          if (to == 'USD') {
            return (
              statusCode: 200,
              body: {'BTC': 1.0, 'sats': 100000000, 'USD': 95000.0},
            );
          }
        }
        return (statusCode: 404, body: {'detail': 'Not Found'});
      });

      final rates = await fixture.service.getExchangeRates(
        currencies: ['CUP', 'USD'],
        serverUrl: 'https://lachispa.me/',
      );

      expect(rates['CUP'], 47111977.5);
      expect(rates['USD'], 95000.0);
      expect(
        fixture.adapter.requests.every(
          (r) => r.path == 'https://lachispa.me/api/v1/conversion',
        ),
        isTrue,
      );
    });

    test(
        'testCurrencyAvailability returns true via POST /api/v1/conversion when lnurlp returns 404',
        () async {
      final fixture = _serviceWith((options) {
        if (options.method == 'POST' &&
            options.path.endsWith('/api/v1/conversion')) {
          return (
            statusCode: 200,
            body: {'BTC': 1.0, 'sats': 100000000, 'CUP': 47111977.5},
          );
        }
        return (statusCode: 404, body: {'detail': 'Not Found'});
      });

      final available = await fixture.service.testCurrencyAvailability(
        currency: 'CUP',
        serverUrl: 'https://lachispa.me',
      );

      expect(available, isTrue);
      expect(fixture.adapter.requests, hasLength(1));
    });

    test(
        'testCurrencyAvailability returns false when core conversion rejects unsupported currency with 400',
        () async {
      final fixture = _serviceWith((options) {
        if (options.method == 'POST' &&
            options.path.endsWith('/api/v1/conversion')) {
          return (statusCode: 400, body: {'detail': 'Currency not allowed'});
        }
        return (statusCode: 200, body: {'rate': 100.0});
      });

      final available = await fixture.service.testCurrencyAvailability(
        currency: 'XYZ',
        serverUrl: 'https://lachispa.me',
      );

      expect(available, isFalse);
      // Should not fall back to lnurlp when core conversion explicitly rejected it.
      expect(fixture.adapter.requests, hasLength(1));
    });

    test(
        'falls back to legacy /lnurlp/api/v1/rate/<currency> when /api/v1/conversion returns 404',
        () async {
      final fixture = _serviceWith((options) {
        if (options.method == 'POST' &&
            options.path.endsWith('/api/v1/conversion')) {
          return (statusCode: 404, body: {'detail': 'Not Found'});
        }
        if (options.method == 'GET' &&
            options.path.endsWith('/lnurlp/api/v1/rate/EUR')) {
          return (statusCode: 200, body: {'rate': 88000.0});
        }
        return (statusCode: 404, body: {'detail': 'Not Found'});
      });

      final available = await fixture.service.testCurrencyAvailability(
        currency: 'EUR',
        serverUrl: 'https://legacy.lnbits.test',
      );
      final rates = await fixture.service.getExchangeRates(
        currencies: ['EUR'],
        serverUrl: 'https://legacy.lnbits.test',
      );

      expect(available, isTrue);
      expect(rates['EUR'], 88000.0);
    });
  });
}
