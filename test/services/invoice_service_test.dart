import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_client.dart';
import 'package:lachispa/core/api/api_error.dart';
import 'package:lachispa/services/invoice_service.dart';
import 'package:lachispa/services/payment_error.dart';

import '../helpers/fake_http_adapter.dart';

ApiClient _clientWith(FakeHttpClientAdapter adapter) {
  final client = ApiClient();
  client.dio.httpClientAdapter = adapter;
  return client;
}

Matcher _apiError(ApiErrorKind kind, {String? detail}) {
  var matcher = isA<ApiError>().having((error) => error.kind, 'kind', kind);
  if (detail != null) {
    matcher = matcher.having((error) => error.detail, 'detail', detail);
  }
  return matcher;
}

void main() {
  group('InvoiceService.createInvoice fallbacks', () {
    test('a 400 is not replaced by a later generic 404', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          return jsonResponse(400, {'detail': 'Invalid amount'});
        }
        return jsonResponse(404, {'detail': 'Not Found'});
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.createInvoice(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          amount: 1000,
        ),
        throwsA(_apiError(ApiErrorKind.validation, detail: 'Invalid amount')),
      );
      expect(adapter.requests.length, greaterThan(1));
    });

    test('a stale wallet key stops the fallback chain', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          return jsonResponse(404, {'detail': 'Wallet not found.'});
        }
        return jsonResponse(404, {'detail': 'Not Found'});
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.createInvoice(
          serverUrl: 'https://lnbits.test',
          adminKey: 'stale-key',
          amount: 1000,
        ),
        throwsA(_apiError(ApiErrorKind.walletKeyStale)),
      );
      expect(adapter.requests.length, 1);
    });

    test('a generic 404 still tries alternative routes', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          return jsonResponse(404, {'detail': 'Not Found'});
        }
        return jsonResponse(201, {
          'payment_hash': 'hash',
          'payment_request': 'lnbc1fallback',
          'amount': 1000,
          'memo': 'fallback',
        });
      });
      final service = InvoiceService(client: _clientWith(adapter));

      final invoice = await service.createInvoice(
        serverUrl: 'https://lnbits.test',
        adminKey: 'admin-key',
        amount: 1000,
      );

      expect(invoice.paymentRequest, 'lnbc1fallback');
      expect(adapter.requests.length, 2);
    });
  });

  group('InvoiceService.createInvoice fiat metadata (#117)', () {
    test('sends the fiat amount in extra and leaves the memo untouched',
        () async {
      final bodies = <Map<String, dynamic>>[];
      final paths = <String>[];
      final adapter = FakeHttpClientAdapter((options) {
        paths.add(options.uri.path);
        bodies.add(Map<String, dynamic>.from(options.data as Map));
        return jsonResponse(400, {'detail': 'Invalid amount'});
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.createInvoice(
          serverUrl: 'https://lnbits.test',
          adminKey: 'invoice-key',
          amount: 50000,
          memo: 'Coffee',
          comment: 'Coffee',
          originalFiatCurrency: 'CUP',
          originalFiatAmount: 25,
          originalFiatRate: 2000,
        ),
        throwsA(_apiError(ApiErrorKind.validation)),
      );

      expect(paths.first, '/api/v1/payments');
      expect(bodies.first['memo'], 'Coffee');
      expect(bodies.first['extra'], {
        'fiat_currency': 'CUP',
        'fiat_amount': 25.0,
        'fiat_rate': 2000.0,
        'btc_rate': 50000.0,
        'comment': 'Coffee',
      });
      expect(
        bodies.map((body) => body['memo'] ?? body['description']),
        everyElement('Coffee'),
      );
    });
  });

  group('InvoiceService.sendPayment errors', () {
    test('maps LNbits amountless rejection to amountlessInvoice', () async {
      final adapter = FakeHttpClientAdapter((options) {
        return jsonResponse(400, {
          'detail': 'Amountless invoices not supported.',
        });
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.sendPayment(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          bolt11: 'lnbc1${'a' * 30}',
          amount: 1000,
        ),
        throwsA(
          isA<PaymentError>()
              .having(
                (error) => error.kind,
                'kind',
                PaymentErrorKind.amountlessInvoice,
              )
              .having(
                (error) => error.rawDetail,
                'rawDetail',
                'Amountless invoices not supported.',
              ),
        ),
      );
    });
  });

  group('InvoiceService.decodeBolt11 fallbacks', () {
    test('a 422 is not replaced by a later generic 404', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          return jsonResponse(422, {'detail': 'Failed to decode invoice'});
        }
        return jsonResponse(404, {'detail': 'Not Found'});
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.decodeBolt11(
          serverUrl: 'https://lnbits.test',
          invoiceKey: 'invoice-key',
          bolt11: 'lnbc1invalid',
        ),
        throwsA(
          _apiError(
            ApiErrorKind.validation,
            detail: 'Failed to decode invoice',
          ),
        ),
      );
      expect(adapter.requests.length, greaterThan(1));
    });

    test('a stale wallet key stops the fallback chain', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          return jsonResponse(404, {'detail': 'Wallet not found.'});
        }
        return jsonResponse(404, {'detail': 'Not Found'});
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.decodeBolt11(
          serverUrl: 'https://lnbits.test',
          invoiceKey: 'stale-key',
          bolt11: 'lnbc1invalid',
        ),
        throwsA(_apiError(ApiErrorKind.walletKeyStale)),
      );
      expect(adapter.requests.length, 1);
    });

    test('a generic 404 still tries alternative routes', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          return jsonResponse(404, {'detail': 'Not Found'});
        }
        return jsonResponse(200, {
          'amount_msat': 1000,
          'description': 'fallback',
          'payment_hash': 'hash',
          'timestamp': 0,
          'destination': 'destination',
        });
      });
      final service = InvoiceService(client: _clientWith(adapter));

      final decoded = await service.decodeBolt11(
        serverUrl: 'https://lnbits.test',
        invoiceKey: 'invoice-key',
        bolt11: 'lnbc1fallback',
      );

      expect(decoded.description, 'fallback');
      expect(adapter.requests.length, 2);
    });
  });

  group('InvoiceService.sendPayment transport errors', () {
    test('receiveTimeout stops after a single POST and throws PaymentError.timeout', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.receiveTimeout,
          );
        }
        return jsonResponse(404, {'detail': 'Not Found'});
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.sendPayment(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          bolt11: 'lnbc1000n1testinvoiceplaceholder',
        ),
        throwsA(
          isA<PaymentError>().having(
            (e) => e.kind,
            'kind',
            PaymentErrorKind.timeout,
          ),
        ),
      );
      expect(adapter.requests.length, 1);
    });

    test('connectionError stops after a single POST and throws PaymentError.networkError', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return jsonResponse(400, {'detail': 'Bad Request'});
      });
      final service = InvoiceService(client: _clientWith(adapter));

      await expectLater(
        service.sendPayment(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          bolt11: 'lnbc1000n1testinvoiceplaceholder',
        ),
        throwsA(
          isA<PaymentError>().having(
            (e) => e.kind,
            'kind',
            PaymentErrorKind.networkError,
          ),
        ),
      );
      expect(adapter.requests.length, 1);
    });

    test('404 still falls through to the next candidate endpoint', () async {
      var calls = 0;
      final adapter = FakeHttpClientAdapter((options) {
        calls++;
        if (calls == 1) {
          return jsonResponse(404, {'detail': 'Not Found'});
        }
        return jsonResponse(201, {
          'payment_hash': 'hash123',
          'status': 'complete',
        });
      });
      final service = InvoiceService(client: _clientWith(adapter));

      final result = await service.sendPayment(
        serverUrl: 'https://lnbits.test',
        adminKey: 'admin-key',
        bolt11: 'lnbc1000n1testinvoiceplaceholder',
      );

      expect(result['status'], 'complete');
      expect(adapter.requests.length, 2);
    });
  });
}
