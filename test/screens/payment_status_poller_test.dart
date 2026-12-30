import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_client.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/providers/wallet_provider.dart';
import 'package:lachispa/screens/payment_result_screen.dart';
import 'package:lachispa/screens/payment_status_poller.dart';
import 'package:lachispa/services/invoice_service.dart';
import 'package:lachispa/services/wallet_service.dart';

import '../helpers/fake_http_adapter.dart';

InvoiceService _serviceWith(FakeHttpClientAdapter adapter) {
  final client = ApiClient();
  client.dio.httpClientAdapter = adapter;
  return InvoiceService(client: client);
}

WalletInfo _wallet({String inKey = 'invoice-key'}) {
  return WalletInfo.fromJson({
    'id': 'w1',
    'name': 'Wallet',
    'adminkey': 'admin-key',
    'inkey': inKey,
    'balance_msat': 0,
  });
}

void main() {
  const hash = 'abc123';

  group('InvoiceService.getPaymentStatus', () {
    Future<PaymentStatusSnapshot> statusFor(Object body) {
      final adapter = FakeHttpClientAdapter((_) => jsonResponse(200, body));
      return _serviceWith(adapter).getPaymentStatus(
        serverUrl: 'https://lnbits.test',
        apiKey: 'invoice-key',
        paymentHash: hash,
      );
    }

    test('reads a paid payment, which has no top-level status', () async {
      final snapshot = await statusFor({
        'paid': true,
        'preimage': 'secret',
        'details': {'status': 'success', 'fee': -3000},
      });

      expect(snapshot.status, 'success');
      expect(snapshot.feeMsat, -3000);
    });

    test('reads a failed payment', () async {
      final snapshot = await statusFor({
        'paid': false,
        'status': 'failed',
        'details': {'status': 'failed', 'fee': -50000},
      });

      expect(snapshot.status, 'failed');
    });

    test('reads a pending payment, with or without a status field', () async {
      expect(
        (await statusFor({'paid': false, 'status': 'pending'})).status,
        'pending',
      );
      expect((await statusFor({'paid': false})).status, 'pending');
    });

    test('sends the given key to the payment endpoint', () async {
      final adapter =
          FakeHttpClientAdapter((_) => jsonResponse(200, {'paid': false}));
      await _serviceWith(adapter).getPaymentStatus(
        serverUrl: 'lnbits.test',
        apiKey: 'invoice-key',
        paymentHash: hash,
      );

      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(
        request.uri.toString(),
        'https://lnbits.test/api/v1/payments/$hash',
      );
      expect(request.headers['X-API-KEY'], 'invoice-key');
    });

    test('throws on a server error instead of reporting a status', () async {
      final adapter =
          FakeHttpClientAdapter((_) => jsonResponse(500, {'detail': 'boom'}));

      await expectLater(
        _serviceWith(adapter).getPaymentStatus(
          serverUrl: 'https://lnbits.test',
          apiKey: 'invoice-key',
          paymentHash: hash,
        ),
        throwsA(anything),
      );
    });
  });

  group('buildPaymentStatusPoller', () {
    PaymentStatusPoller? pollerFor(
      FakeHttpClientAdapter adapter, {
      Object? paymentHash = hash,
      WalletInfo? wallet,
    }) {
      return buildPaymentStatusPoller(
        invoiceService: _serviceWith(adapter),
        walletProvider: WalletProvider(WalletService()),
        serverUrl: 'https://lnbits.test',
        wallet: wallet ?? _wallet(),
        paymentHash: paymentHash,
      );
    }

    test('is null without a payment hash', () {
      final adapter = FakeHttpClientAdapter((_) => jsonResponse(200, {}));

      expect(pollerFor(adapter, paymentHash: null), isNull);
      expect(pollerFor(adapter, paymentHash: '  '), isNull);
    });

    test('uses the invoice key and maps the answer', () async {
      final adapter = FakeHttpClientAdapter(
        (_) => jsonResponse(200, {
          'paid': true,
          'details': {'fee': -2000},
        }),
      );

      final update = await pollerFor(adapter)!();

      expect(update.status, PaymentResultStatus.completed);
      expect(update.feeMsat, -2000);
      expect(adapter.requests.first.headers['X-API-KEY'], 'invoice-key');
    });

    test('falls back to the admin key when there is no invoice key', () async {
      final adapter =
          FakeHttpClientAdapter((_) => jsonResponse(200, {'paid': false}));

      final update = await pollerFor(adapter, wallet: _wallet(inKey: ''))!();

      expect(update.status, PaymentResultStatus.pending);
      expect(adapter.requests.single.headers['X-API-KEY'], 'admin-key');
    });
  });
}
