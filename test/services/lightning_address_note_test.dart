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

void main() {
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
