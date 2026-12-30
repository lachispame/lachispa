import 'dart:async';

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
  String? lastReadKey;
  String? lastBalanceWalletId;
  String? lastAuthToken;
  String adminKeyAfterRotation = 'new-admin';
  Completer<List<WalletInfo>>? pendingReload;
  Completer<WalletBalance>? pendingBalance;
  bool failRetryWithNetworkError = false;

  @override
  Future<List<WalletInfo>> getUserWallets({
    required String serverUrl,
    required String authToken,
  }) async {
    listCalls++;
    lastAuthToken = authToken;
    if (failListOnce && listCalls == 1) {
      throw WalletException('Network error');
    }
    if (pendingReload != null && listCalls >= 2) {
      return pendingReload!.future;
    }
    // The first load mirrors the keys the user already had; a later load
    // simulates the server having rotated them.
    final adminKey = listCalls == 1 ? 'old-admin' : adminKeyAfterRotation;
    return [
      _wallet('w1', adminKey: adminKey),
      _wallet('w2', adminKey: adminKey),
    ];
  }

  @override
  Future<WalletBalance> getWalletBalance({
    required String serverUrl,
    required String walletId,
    required String apiKey,
  }) async {
    balanceCalls++;
    lastReadKey = apiKey;
    lastBalanceWalletId = walletId;
    if (balanceCalls <= staleBalanceResponses) {
      throw _staleKey();
    }
    if (failRetryWithNetworkError) {
      throw WalletException(
        'Network error',
        apiError: const ApiError(ApiErrorKind.network),
      );
    }
    if (pendingBalance != null) {
      return pendingBalance!.future;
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
      expect(service.lastReadKey, 'in-new-admin');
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

    test('preserves currently selected wallet without a saved preference',
        () async {
      final service = _FakeWalletService(staleBalanceResponses: 1);
      final provider = await _initializedProvider(service);

      // Select w2 in memory without persisting a preference (matching Home
      // wallet selector behavior).
      final w2 = provider.wallets.firstWhere((w) => w.id == 'w2');
      provider.setPrimaryWallet(w2);
      expect(provider.primaryWallet?.id, 'w2');

      service.adminKeyAfterRotation = 'rotated-admin';
      await provider.refreshPrimaryBalance(serverUrl: 'https://lnbits.test');

      expect(provider.primaryWallet?.id, 'w2');
      expect(provider.primaryWallet?.adminKey, 'rotated-admin');
      expect(service.lastBalanceWalletId, 'w2');
      expect(
        provider.consumeKeyRotationNotice(),
        WalletKeyRotation.recovered,
      );
    });

    test('discards in-flight reload completions after reset()', () async {
      final service = _FakeWalletService(staleBalanceResponses: 0);
      final provider = await _initializedProvider(service);

      final completer = Completer<List<WalletInfo>>();
      service.pendingReload = completer;

      final reloadFuture = provider.reloadWallets();
      provider.reset();

      completer.complete([
        _wallet('w1', adminKey: 'leaked-admin'),
      ]);

      final reloaded = await reloadFuture;
      expect(reloaded, isFalse);
      expect(provider.wallets, isEmpty);
      expect(provider.primaryWallet, isNull);
      expect(provider.isInitialized, isFalse);
    });

    test('retains QR warning when retry fails transiently after key rotation',
        () async {
      final service = _FakeWalletService(staleBalanceResponses: 1);
      final provider = await _initializedProvider(service);

      service.adminKeyAfterRotation = 'rotated-admin';
      service.failRetryWithNetworkError = true;

      await provider.refreshPrimaryBalance(serverUrl: 'https://lnbits.test');

      expect(provider.primaryWallet?.adminKey, 'rotated-admin');
      expect(
        provider.consumeKeyRotationNotice(),
        WalletKeyRotation.recovered,
      );
    });

    test('does not apply in-flight w1 balance to w2 after wallet switch',
        () async {
      final service = _FakeWalletService(staleBalanceResponses: 0);
      final provider = await _initializedProvider(service);

      final balanceCompleter = Completer<WalletBalance>();
      service.pendingBalance = balanceCompleter;

      final refreshFuture = provider.refreshPrimaryBalance(
        serverUrl: 'https://lnbits.test',
      );

      // User switches to w2 while w1's balance request is in flight.
      final w2 = provider.wallets.firstWhere((w) => w.id == 'w2');
      provider.setPrimaryWallet(w2);

      balanceCompleter.complete(
        WalletBalance(id: 'w1', name: 'Wallet w1', balanceMsat: 9999000),
      );
      await refreshFuture;

      expect(provider.primaryWallet?.id, 'w2');
      expect(provider.primaryBalance, 1000);
      expect(
        provider.wallets.firstWhere((w) => w.id == 'w1').balanceSats,
        9999,
      );
    });
  });

  group('invoice key reads', () {
    test('balance uses the invoice key', () async {
      final service = _FakeWalletService(staleBalanceResponses: 0);
      final provider = await _initializedProvider(service);

      await provider.refreshPrimaryBalance(serverUrl: 'https://lnbits.test');

      expect(service.lastReadKey, 'in-old-admin');
      expect(provider.consumeKeyRotationNotice(), isNull);
    });

    test('falls back to the admin key once when the invoice key is '
        'rejected', () async {
      final service = _ForbiddenInvoiceKeyService();
      final provider = await _initializedProvider(service);

      await provider.refreshPrimaryBalance(serverUrl: 'https://lnbits.test');

      expect(service.balanceCalls, 2);
      expect(service.lastReadKey, 'old-admin');
      expect(provider.primaryBalance, 2500);
      expect(provider.consumeKeyRotationNotice(), isNull);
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

    test('updateSessionToken updates reload token without clearing wallets',
        () async {
      final service = _FakeWalletService();
      final provider = await _initializedProvider(service);
      final selectedBefore = provider.primaryWallet?.id;

      provider.updateSessionToken(
        serverUrl: 'https://lnbits.test',
        authToken: 'rotated-mfa-jwt',
        username: 'alice',
      );

      expect(provider.wallets, hasLength(2));
      expect(provider.primaryWallet?.id, selectedBefore);

      await provider.reloadWallets();
      expect(service.lastAuthToken, 'rotated-mfa-jwt');
    });
  });
}

class _FailingBalanceService extends _FakeWalletService {
  @override
  Future<WalletBalance> getWalletBalance({
    required String serverUrl,
    required String walletId,
    required String apiKey,
  }) async {
    balanceCalls++;
    throw WalletException('Server error');
  }
}

class _ForbiddenInvoiceKeyService extends _FakeWalletService {
  _ForbiddenInvoiceKeyService() : super(staleBalanceResponses: 0);

  @override
  Future<WalletBalance> getWalletBalance({
    required String serverUrl,
    required String walletId,
    required String apiKey,
  }) async {
    balanceCalls++;
    lastReadKey = apiKey;
    if (apiKey.startsWith('in-')) {
      throw WalletException(
        'Forbidden',
        apiError: ApiError(ApiErrorKind.forbidden, statusCode: 403),
      );
    }
    return WalletBalance(
      id: walletId,
      name: 'Wallet $walletId',
      balanceMsat: 2500000,
    );
  }
}
