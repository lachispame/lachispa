import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lachispa/core/api/api_error.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/providers/wallet_provider.dart';
import 'package:lachispa/services/wallet_service.dart';

WalletInfo _wallet(String id, {String adminKey = 'old-admin'}) {
  return WalletInfo(
    id: id,
    name: 'Wallet $id',
    adminKey: adminKey,
    inKey: 'in-$adminKey',
    balanceMsat: 1000000,
  );
}

WalletException _staleKey() {
  return WalletException(
    'Wallet not found',
    apiError: ApiError(ApiErrorKind.walletKeyStale, statusCode: 404),
  );
}

class _FakeWalletService extends WalletService {
  _FakeWalletService({
    this.staleBalanceResponses = 1,
    this.failListOnce = false,
  });

  int staleBalanceResponses;
  bool failListOnce;

  int listCalls = 0;
  int balanceCalls = 0;
  String? lastAdminKey;
  String adminKeyAfterRotation = 'new-admin';

  @override
  Future<List<WalletInfo>> getUserWallets({
    required String serverUrl,
    required String authToken,
  }) async {
    listCalls++;
    if (failListOnce && listCalls == 1) {
      throw WalletException('Network error');
    }
    return [
      _wallet('w1', adminKey: adminKeyAfterRotation),
      _wallet('w2', adminKey: adminKeyAfterRotation),
    ];
  }

  @override
  Future<WalletBalance> getWalletBalance({
    required String serverUrl,
    required String walletId,
    required String adminKey,
  }) async {
    balanceCalls++;
    lastAdminKey = adminKey;
    if (balanceCalls <= staleBalanceResponses) {
      throw _staleKey();
    }
    return WalletBalance(id: walletId, name: 'Wallet $walletId', balanceMsat: 2500000);
  }
}

Future<WalletProvider> _initializedProvider(_FakeWalletService service) async {
  final provider = WalletProvider(service);
  await provider.initializeWallets(
    serverUrl: 'https://lnbits.test',
    authToken: 'jwt',
    username: 'alice',
  );
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('stale wallet key recovery', () {
    test('reloads wallets and retries the balance once', () async {
      final service = _FakeWalletService(staleBalanceResponses: 1);
      final provider = await _initializedProvider(service);

      expect(provider.isInitialized, isTrue);
      expect(service.listCalls, 1);

      await provider.refreshPrimaryBalance(serverUrl: 'https://lnbits.test');

      expect(service.balanceCalls, 2);
      expect(service.listCalls, 2, reason: 'wallets must be reloaded once');
      expect(service.lastAdminKey, 'new-admin');
      expect(provider.primaryWallet?.adminKey, 'new-admin');
      expect(provider.primaryBalance, 2500);
      expect(
        provider.consumeKeyRotationNotice(),
        WalletKeyRotation.recovered,
      );
      expect(provider.consumeKeyRotationNotice(), isNull);
    });

    test('reports unrecoverable when the retry still fails', () async {
      final service = _FakeWalletService(staleBalanceResponses: 5);
      final provider = await _initializedProvider(service);

      await provider.refreshPrimaryBalance(serverUrl: 'https://lnbits.test');

      expect(service.balanceCalls, 2);
      expect(service.listCalls, 2);
      expect(
        provider.consumeKeyRotationNotice(),
        WalletKeyRotation.unrecoverable,
      );
      expect(provider.error, contains('Error refreshing balance'));
    });

    test('does not retry unrelated errors', () async {
      final provider = WalletProvider(_FailingBalanceService());

      await provider.initializeWallets(
        serverUrl: 'https://lnbits.test',
        authToken: 'jwt',
        username: 'alice',
      );
      await provider.refreshPrimaryBalance(serverUrl: 'https://lnbits.test');

      expect(provider.consumeKeyRotationNotice(), isNull);
      expect(provider.error, contains('Error refreshing balance'));
    });
  });

  group('wallet initialization', () {
    test('failure does not mark wallets as initialized', () async {
      final service = _FakeWalletService(failListOnce: true);
      final provider = WalletProvider(service);

      await provider.initializeWallets(
        serverUrl: 'https://lnbits.test',
        authToken: 'jwt',
        username: 'alice',
      );

      expect(provider.isInitialized, isFalse);

      await provider.initializeWallets(
        serverUrl: 'https://lnbits.test',
        authToken: 'jwt',
        username: 'alice',
      );

      expect(provider.isInitialized, isTrue);
      expect(provider.wallets, hasLength(2));
    });

    test('force reloads even when already initialized', () async {
      final service = _FakeWalletService();
      final provider = await _initializedProvider(service);

      await provider.initializeWallets(
        serverUrl: 'https://lnbits.test',
        authToken: 'jwt',
        username: 'alice',
        force: true,
      );

      expect(service.listCalls, 2);
    });
  });
}

class _FailingBalanceService extends _FakeWalletService {
  @override
  Future<WalletBalance> getWalletBalance({
    required String serverUrl,
    required String walletId,
    required String adminKey,
  }) async {
    balanceCalls++;
    throw WalletException('Server error');
  }
}
