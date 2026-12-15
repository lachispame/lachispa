import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/api/api_client.dart';
import 'package:lachispa/core/api/api_error.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/services/wallet_service.dart';

import '../helpers/fake_http_adapter.dart';

ApiClient _clientWith(FakeHttpClientAdapter adapter) {
  final client = ApiClient();
  client.dio.httpClientAdapter = adapter;
  return client;
}

void main() {
  group('WalletService.getWalletTransactions', () {
    test('propagates 403 immediately without trying legacy endpoints', () async {
      final adapter = FakeHttpClientAdapter((options) {
        if (options.path.endsWith('/api/v1/payments')) {
          return jsonResponse(403, {'detail': 'Admin key required'});
        }
        return jsonResponse(404, {'detail': 'Not Found'});
      });
      final service = WalletService(client: _clientWith(adapter));

      await expectLater(
        service.getWalletTransactions(
          serverUrl: 'https://lnbits.test',
          walletId: 'w1',
          apiKey: 'in-key-1',
        ),
        throwsA(
          isA<WalletException>().having(
            (e) => e.apiError?.kind,
            'apiError.kind',
            ApiErrorKind.forbidden,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.path, endsWith('/api/v1/payments'));
      expect(adapter.requests.single.headers['X-Api-Key'], 'in-key-1');
    });

    test('propagates 404 stale key immediately without masking as empty', () async {
      final adapter = FakeHttpClientAdapter((options) {
        return jsonResponse(404, {'detail': 'Wallet not found.'});
      });
      final service = WalletService(client: _clientWith(adapter));

      await expectLater(
        service.getWalletTransactions(
          serverUrl: 'https://lnbits.test',
          walletId: 'w1',
          apiKey: 'stale-in-key',
        ),
        throwsA(
          isA<WalletException>().having(
            (e) => e.apiError?.kind,
            'apiError.kind',
            ApiErrorKind.walletKeyStale,
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });
  });
}
