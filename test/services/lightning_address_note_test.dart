import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_client.dart';
import 'package:lachispa/models/transaction_info.dart';
import 'package:lachispa/services/invoice_service.dart';

import '../helpers/fake_http_adapter.dart';

ApiClient _clientWith(FakeHttpClientAdapter adapter) {
  final client = ApiClient();
  client.dio.httpClientAdapter = adapter;
  return client;
}

Map<String, dynamic> _payRequestMetadata({int? commentAllowed}) => {
  'tag': 'payRequest',
  'callback': 'https://receiver.test/lnurlp/api/v1/lnurl/cb/1',
  'minSendable': 1000,
  'maxSendable': 1000000000,
  'metadata': '[["text/plain","Pay to alice@receiver.test"]]',
  if (commentAllowed != null) 'commentAllowed': commentAllowed,
};

/// Fake LNbits 1.3+ plus a payee: the legacy body of
/// `POST /api/v1/payments/lnurl` is rejected the way LNbits does it.
class _Lnbits13Server {
  _Lnbits13Server({
    this.nativeDetail = 'Missing LNURL or LnurlPayResponse data.',
    this.invoiceAmountMsat = 100000,
  });

  final String nativeDetail;
  final int invoiceAmountMsat;
  final List<String> calls = [];
  Map<String, dynamic>? callbackQuery;
  String? decodeKey;
  Map<String, dynamic>? paymentBody;

  late final FakeHttpClientAdapter adapter = FakeHttpClientAdapter((options) {
    final uri = options.uri;
    calls.add('${options.method} ${uri.host}${uri.path}');
    if (uri.host == 'receiver.test') {
      if (uri.path.startsWith('/.well-known/lnurlp/')) {
        return jsonResponse(200, _payRequestMetadata(commentAllowed: 150));
      }
      callbackQuery = Map<String, dynamic>.from(uri.queryParameters);
      return jsonResponse(200, {'pr': 'lnbc1u1ptestinvoice0000000000000', 'routes': []});
    }
    switch (uri.path) {
      case '/api/v1/payments/lnurl':
        return jsonResponse(400, {'detail': nativeDetail});
      case '/api/v1/payments/decode':
        decodeKey = options.headers['X-API-KEY'] as String?;
        return jsonResponse(200, {
          'amount_msat': invoiceAmountMsat,
          'payment_hash': 'hash-ln',
          'description': '',
        });
      case '/api/v1/payments':
        paymentBody = Map<String, dynamic>.from(options.data as Map);
        return jsonResponse(201, {'payment_hash': 'hash-ln'});
    }
    return jsonResponse(404, {'detail': 'Not Found'});
  });
}

void main() {
  group('Lightning Address on LNbits 1.3+ (#117)', () {
    test(
      'legacy body rejected: pays through the callback and keeps comment and fiat in extra',
      () async {
        final server = _Lnbits13Server();
        final service = InvoiceService(client: _clientWith(server.adapter));

        final result = await service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          invoiceKey: 'invoice-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
          comment: 'Café',
          originalFiatCurrency: 'USD',
          originalFiatAmount: 1,
          originalFiatRate: 100,
        );

        expect(result['payment_hash'], 'hash-ln');
        expect(server.calls, [
          'GET receiver.test/.well-known/lnurlp/alice',
          'POST lnbits.test/api/v1/payments/lnurl',
          'GET receiver.test/lnurlp/api/v1/lnurl/cb/1',
          'POST lnbits.test/api/v1/payments/decode',
          'POST lnbits.test/api/v1/payments',
        ]);
        expect(server.callbackQuery, {'amount': '100000', 'comment': 'Café'});
        expect(server.decodeKey, 'invoice-key');
        expect(server.paymentBody!['bolt11'], 'lnbc1u1ptestinvoice0000000000000');
        expect(server.paymentBody!['extra'], {
          'comment': 'Café',
          'fiat_currency': 'USD',
          'fiat_amount': 1.0,
          'fiat_rate': 100.0,
          'btc_rate': 1000000.0,
        });
      },
    );

    test('does not pay an invoice for a different amount', () async {
      final server = _Lnbits13Server(invoiceAmountMsat: 5000000);
      final service = InvoiceService(client: _clientWith(server.adapter));

      await expectLater(
        service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
        ),
        throwsA(isA<Exception>()),
      );
      expect(server.paymentBody, isNull);
      expect(server.calls, isNot(contains('POST lnbits.test/api/v1/payments')));
    });

    test('any other rejection of the native endpoint is not retried',
        () async {
      final server = _Lnbits13Server(nativeDetail: 'Insufficient balance.');
      final service = InvoiceService(client: _clientWith(server.adapter));

      await expectLater(
        service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
        ),
        throwsA(anything),
      );
      expect(server.calls, [
        'GET receiver.test/.well-known/lnurlp/alice',
        'POST lnbits.test/api/v1/payments/lnurl',
      ]);
    });

    test('the native request carries no extra field', () async {
      Map<String, dynamic>? postedBody;
      final adapter = FakeHttpClientAdapter((options) {
        if (options.method == 'GET') {
          return jsonResponse(200, _payRequestMetadata(commentAllowed: 150));
        }
        postedBody = Map<String, dynamic>.from(options.data as Map);
        return jsonResponse(201, {'payment_hash': 'hash123'});
      });

      final service = InvoiceService(client: _clientWith(adapter));
      await service.sendPaymentToLightningAddress(
        serverUrl: 'https://lnbits.test',
        adminKey: 'admin-key',
        lightningAddress: 'alice@receiver.test',
        amountSats: 100,
        originalFiatCurrency: 'USD',
        originalFiatAmount: 1,
        originalFiatRate: 100,
      );

      expect(postedBody!.keys.toSet(), {
        'description_hash',
        'callback',
        'amount',
        'description',
      });
    });
  });

  group('Lightning Address note preservation (#45)', () {
    test(
      'sends trimmed note as both description and comment on native /api/v1/payments/lnurl',
      () async {
        Map<String, dynamic>? postedBody;
        final adapter = FakeHttpClientAdapter((options) {
          if (options.method == 'GET') {
            return jsonResponse(200, _payRequestMetadata(commentAllowed: 150));
          }
          postedBody = Map<String, dynamic>.from(options.data as Map);
          return jsonResponse(201, {
            'payment_hash': 'hash123',
            'status': 'complete',
          });
        });

        final service = InvoiceService(client: _clientWith(adapter));
        await service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
          comment: '  Café con leche  ',
        );

        expect(postedBody, isNotNull);
        expect(postedBody!['description'], 'Café con leche');
        expect(postedBody!['comment'], 'Café con leche');
      },
    );

    test(
      'uses default description and omits comment when note is blank',
      () async {
        Map<String, dynamic>? postedBody;
        final adapter = FakeHttpClientAdapter((options) {
          if (options.method == 'GET') {
            return jsonResponse(200, _payRequestMetadata(commentAllowed: 150));
          }
          postedBody = Map<String, dynamic>.from(options.data as Map);
          return jsonResponse(201, {'payment_hash': 'hash123'});
        });

        final service = InvoiceService(client: _clientWith(adapter));
        await service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
          comment: '   ',
        );

        expect(postedBody, isNotNull);
        expect(postedBody!['description'], 'Payment to alice@receiver.test');
        expect(postedBody!.containsKey('comment'), isFalse);
      },
    );

    test(
      'respects commentAllowed: truncates Unicode-safely and omits when 0 or absent while preserving sender description',
      () async {
        Map<String, dynamic>? postedBody;
        int? allowed = 5;
        final adapter = FakeHttpClientAdapter((options) {
          if (options.method == 'GET') {
            return jsonResponse(
              200,
              _payRequestMetadata(commentAllowed: allowed),
            );
          }
          postedBody = Map<String, dynamic>.from(options.data as Map);
          return jsonResponse(201, {'payment_hash': 'hash123'});
        });

        final service = InvoiceService(client: _clientWith(adapter));
        await service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
          comment: '1234567890',
        );
        expect(postedBody!['comment'], '12345');
        expect(postedBody!['description'], '1234567890');

        // Surrogate-pair emoji must not be split when truncating to 1 char.
        allowed = 1;
        postedBody = null;
        await service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
          comment: '😀☕',
        );
        expect(postedBody!['comment'], '😀');

        // commentAllowed == 0 omits comment.
        allowed = 0;
        postedBody = null;
        await service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
          comment: 'My private note',
        );
        expect(postedBody!.containsKey('comment'), isFalse);
        expect(postedBody!['description'], 'My private note');

        // Absent commentAllowed (LUD-12 default = 0) also omits comment.
        allowed = null;
        postedBody = null;
        await service.sendPaymentToLightningAddress(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          lightningAddress: 'alice@receiver.test',
          amountSats: 100,
          comment: 'No commentAllowed field',
        );
        expect(postedBody!.containsKey('comment'), isFalse);
        expect(postedBody!['description'], 'No commentAllowed field');
      },
    );

    test(
      'TransactionInfo extracts extra.comment and prioritizes it in displayMemo',
      () {
        final received = TransactionInfo.fromJson({
          'payment_hash': 'h1',
          'wallet_id': 'w1',
          'amount': 100000,
          'memo': 'Pay to alice@receiver.test',
          'time': 1700000000,
          'pending': false,
          'extra': {'tag': 'lnurlp', 'comment': 'Gracias por el café'},
        });

        expect(received.comment, 'Gracias por el café');
        expect(received.displayMemo, 'Gracias por el café');
        expect(received.memo, 'Pay to alice@receiver.test');

        final noComment = TransactionInfo.fromJson({
          'payment_hash': 'h2',
          'wallet_id': 'w1',
          'amount': 100000,
          'memo': 'Regular invoice memo',
          'time': 1700000000,
          'pending': false,
          'extra': {'comment': '   '},
        });

        expect(noComment.comment, isNull);
        expect(noComment.displayMemo, 'Regular invoice memo');
      },
    );

    test(
      'sendPayment forwards memo and extra.comment to POST /api/v1/payments for sender history',
      () async {
        Map<String, dynamic>? postedBody;
        final adapter = FakeHttpClientAdapter((options) {
          postedBody = Map<String, dynamic>.from(options.data as Map);
          return jsonResponse(201, {
            'payment_hash': 'hash456',
            'status': 'complete',
          });
        });

        final service = InvoiceService(client: _clientWith(adapter));
        await service.sendPayment(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          bolt11: 'lnbc100n1p3testinvoice0000000000',
          memo: '  Pago de café  ',
          extra: const {'comment': 'Pago de café'},
        );

        expect(postedBody, isNotNull);
        expect(postedBody!['memo'], 'Pago de café');
        expect(postedBody!['extra'], {'comment': 'Pago de café'});
      },
    );

    test(
      'sendPayment keeps extra.comment when fiat metadata is attached (#117)',
      () async {
        Map<String, dynamic>? postedBody;
        final adapter = FakeHttpClientAdapter((options) {
          postedBody = Map<String, dynamic>.from(options.data as Map);
          return jsonResponse(201, {'payment_hash': 'hashfiat'});
        });

        final service = InvoiceService(client: _clientWith(adapter));
        await service.sendPayment(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          bolt11: 'lnbc100n1p3testinvoice0000000000',
          memo: 'Pago de café',
          extra: const {'comment': 'Pago de café'},
          originalFiatCurrency: 'CUP',
          originalFiatAmount: 25,
          originalFiatRate: 2000,
        );

        expect(postedBody!['memo'], 'Pago de café');
        expect(postedBody!['extra'], {
          'comment': 'Pago de café',
          'fiat_currency': 'CUP',
          'fiat_amount': 25.0,
          'fiat_rate': 2000.0,
          'btc_rate': 50000.0,
        });
      },
    );

    test(
      'sendPayment omits memo and extra when not provided or blank',
      () async {
        Map<String, dynamic>? postedBody;
        final adapter = FakeHttpClientAdapter((options) {
          postedBody = Map<String, dynamic>.from(options.data as Map);
          return jsonResponse(201, {'payment_hash': 'hash789'});
        });

        final service = InvoiceService(client: _clientWith(adapter));
        await service.sendPayment(
          serverUrl: 'https://lnbits.test',
          adminKey: 'admin-key',
          bolt11: 'lnbc100n1p3testinvoice0000000000',
          memo: '   ',
        );

        expect(postedBody, isNotNull);
        expect(postedBody!.containsKey('memo'), isFalse);
        expect(postedBody!.containsKey('extra'), isFalse);
      },
    );
  });
}
