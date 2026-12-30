import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api/api_error.dart';
import '../services/wallet_service.dart';
import '../models/wallet_info.dart';
import '../models/transaction_info.dart';

/// Result of the automatic recovery after a server-side key rotation.
enum WalletKeyRotation { recovered, unrecoverable }

class WalletProvider extends ChangeNotifier {
  final WalletService _walletService;
  
  List<WalletInfo> _wallets = [];
  WalletInfo? _primaryWallet;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _error;

  // Session context, kept so a stale wallet key can be recovered without
  // asking the UI to pass credentials again.
  String? _sessionServerUrl;
  String? _sessionToken;
  String? _sessionUsername;
  int _sessionGeneration = 0;

  WalletKeyRotation? _keyRotationNotice;
  
  /// Callback to notify wallet changes to other providers
  Function(String walletId)? _onWalletChanged;

  WalletProvider(this._walletService);
  
  void setOnWalletChangedCallback(Function(String walletId) callback) {
    _onWalletChanged = callback;
  }

  /// Generate unique preference key for user+server combination
  String _getPreferredWalletKey(String serverUrl, String username) {
    return 'preferred_wallet_${serverUrl}_$username';
  }

  /// Save preferred wallet for user+server combination
  Future<void> _savePreferredWallet(String serverUrl, String username, String walletId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _getPreferredWalletKey(serverUrl, username);
      await prefs.setString(key, walletId);
      print('[WALLET_PROVIDER] Preferred wallet saved: $walletId for $username@$serverUrl');
    } catch (e) {
      print('[WALLET_PROVIDER] Error saving preferred wallet: $e');
    }
  }

  /// Get preferred wallet for user+server combination
  Future<String?> _getPreferredWallet(String serverUrl, String username) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _getPreferredWalletKey(serverUrl, username);
      final walletId = prefs.getString(key);
      print('[WALLET_PROVIDER] Preferred wallet retrieved: $walletId for $username@$serverUrl');
      return walletId;
    } catch (e) {
      print('[WALLET_PROVIDER] Error getting preferred wallet: $e');
      return null;
    }
  }

  List<WalletInfo> get wallets => _wallets;
  WalletInfo? get primaryWallet => _primaryWallet;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get error => _error;
  bool get hasWallets => _wallets.isNotEmpty;

  /// One-shot notice after a key rotation was detected. Consume it with
  /// [consumeKeyRotationNotice] so the UI can explain what happened.
  WalletKeyRotation? get keyRotationNotice => _keyRotationNotice;

  WalletKeyRotation? consumeKeyRotationNotice() {
    final notice = _keyRotationNotice;
    _keyRotationNotice = null;
    return notice;
  }

  int get primaryBalance => _primaryWallet?.balanceSats ?? 0;
  String get primaryBalanceFormatted => _primaryWallet?.balanceFormatted ?? '0 sats';
  String? get primaryWalletId => _primaryWallet?.id;

  /// Synchronizes a rotated session JWT without clearing loaded wallets or
  /// changing the selected wallet. Used when 2FA enrollment, disable, or
  /// reauthentication replaces the active account token.
  void updateSessionToken({
    required String serverUrl,
    required String authToken,
    String? username,
  }) {
    if (_sessionServerUrl == null) return;
    if (_sessionServerUrl != serverUrl) return;
    if (username != null &&
        _sessionUsername != null &&
        _sessionUsername != username) {
      return;
    }
    _sessionToken = authToken;
  }

  /// Initialize user wallets with saved preference restoration
  Future<void> initializeWallets({
    required String serverUrl,
    required String authToken,
    String? username,
    bool force = false,
  }) async {
    if (_isInitialized && !force) return;

    final isNewSession = _sessionServerUrl != serverUrl ||
        _sessionToken != authToken ||
        (username != null && _sessionUsername != username);
    if (isNewSession) {
      _sessionGeneration++;
    }
    final generation = _sessionGeneration;
    final currentWalletId = isNewSession ? null : _primaryWallet?.id;

    _sessionServerUrl = serverUrl;
    _sessionToken = authToken;
    _sessionUsername = username ?? _sessionUsername;

    _setLoading(true);
    _error = null;

    try {
      print('[WALLET_PROVIDER] Initializing wallets...');
      
      final wallets = await _walletService.getUserWallets(
        serverUrl: serverUrl,
        authToken: authToken,
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw WalletException('Timeout getting wallets - check your connection');
        },
      );

      if (_sessionGeneration != generation) return;

      if (wallets.isNotEmpty) {
        final committed = await _establishPrimaryWallet(
          serverUrl,
          _sessionUsername,
          wallets,
          currentWalletId: currentWalletId,
          generation: generation,
        );
        if (!committed) return;
      } else {
        _wallets = wallets;
        _primaryWallet = null;
        print('[WALLET_PROVIDER] ⚠️ User has no wallets');
      }

      _isInitialized = true;
      print('[WALLET_PROVIDER] ${wallets.length} wallets initialized');
      
    } catch (e) {
      if (_sessionGeneration != generation) return;
      _error = e.toString().replaceFirst('WalletException: ', '');
      print('[WALLET_PROVIDER] Error initializing wallets: $_error');
      // Do not mark as initialized on failure: that blocked every retry until
      // the process was restarted.
      _isInitialized = false;
    } finally {
      if (_sessionGeneration == generation) {
        _setLoading(false);
      }
    }
  }

  /// Establish primary wallet, preferring the currently selected in-memory
  /// wallet id, then the saved preference, then the first wallet.
  ///
  /// Returns `false` if the session generation changed while awaiting
  /// preferences, so stale results are never committed.
  Future<bool> _establishPrimaryWallet(
    String serverUrl,
    String? username,
    List<WalletInfo> wallets, {
    String? currentWalletId,
    required int generation,
  }) async {
    WalletInfo? selectedWallet;

    if (currentWalletId != null) {
      selectedWallet =
          wallets.where((w) => w.id == currentWalletId).firstOrNull;
      if (selectedWallet != null) {
        print('[WALLET_PROVIDER] Preserving active wallet: ${selectedWallet.name}');
      }
    }

    if (selectedWallet == null && username != null) {
      final preferredWalletId = await _getPreferredWallet(serverUrl, username);
      if (_sessionGeneration != generation) return false;
      if (preferredWalletId != null) {
        selectedWallet = wallets.where((w) => w.id == preferredWalletId).firstOrNull;
        if (selectedWallet != null) {
          print('[WALLET_PROVIDER] Using preferred wallet: ${selectedWallet.name}');
        } else {
          print('[WALLET_PROVIDER] Preferred wallet not found, using first');
        }
      }
    }

    if (_sessionGeneration != generation) return false;

    selectedWallet ??= wallets.first;

    _wallets = wallets;
    _primaryWallet = selectedWallet;
    print('[WALLET_PROVIDER] Primary wallet established: ${_primaryWallet!.name}');
    print('[WALLET_PROVIDER] Balance: ${_primaryWallet!.balanceFormatted}');
    return true;
  }

  /// Reloads the wallet list (and its keys) using the stored session.
  ///
  /// Keeps the currently selected wallet by id when it still exists, and
  /// discards completions if the session was reset or replaced while in flight.
  Future<bool> reloadWallets() async {
    final serverUrl = _sessionServerUrl;
    final token = _sessionToken;
    final username = _sessionUsername;
    if (serverUrl == null || token == null) return false;

    final generation = _sessionGeneration;
    final currentWalletId = _primaryWallet?.id;

    try {
      print('[WALLET_PROVIDER] Reloading wallets after key rotation...');
      final wallets = await _walletService.getUserWallets(
        serverUrl: serverUrl,
        authToken: token,
      );

      if (_sessionGeneration != generation) return false;

      if (wallets.isEmpty) {
        _wallets = wallets;
        _primaryWallet = null;
      } else {
        final committed = await _establishPrimaryWallet(
          serverUrl,
          username,
          wallets,
          currentWalletId: currentWalletId,
          generation: generation,
        );
        if (!committed) return false;
      }
      _isInitialized = true;
      _error = null;
      notifyListeners();
      print('[WALLET_PROVIDER] Wallets reloaded: ${wallets.length}');
      return true;
    } catch (e) {
      if (_sessionGeneration != generation) return false;
      _error = e.toString().replaceFirst('WalletException: ', '');
      print('[WALLET_PROVIDER] Error reloading wallets: $_error');
      notifyListeners();
      return false;
    }
  }

  /// Runs a key-authenticated operation and retries it once with reloaded
  /// keys when the server reports that the wallet key is stale (404 after a
  /// server-side `reset-keys`).
  Future<T> _withStaleKeyRecovery<T>(
    Future<T> Function(WalletInfo wallet) operation,
  ) async {
    final wallet = _primaryWallet;
    if (wallet == null) {
      throw WalletException('No primary wallet');
    }

    final generation = _sessionGeneration;

    try {
      return await operation(wallet);
    } on WalletException catch (e) {
      if (e.apiError?.kind != ApiErrorKind.walletKeyStale) rethrow;
      if (_sessionGeneration != generation) rethrow;

      print('[WALLET_PROVIDER] Stale wallet key detected, reloading...');
      final recovered = await reloadWallets();
      if (_sessionGeneration != generation) rethrow;
      final refreshed = _primaryWallet;

      if (!recovered || refreshed == null) {
        _keyRotationNotice = WalletKeyRotation.unrecoverable;
        notifyListeners();
        rethrow;
      }

      final keysChanged = refreshed.adminKey != wallet.adminKey ||
          refreshed.inKey != wallet.inKey;

      try {
        final result = await operation(refreshed);
        if (_sessionGeneration == generation) {
          _keyRotationNotice = WalletKeyRotation.recovered;
          notifyListeners();
        }
        return result;
      } on WalletException catch (retryError) {
        if (_sessionGeneration == generation) {
          if (retryError.apiError?.kind == ApiErrorKind.walletKeyStale) {
            _keyRotationNotice = WalletKeyRotation.unrecoverable;
            notifyListeners();
          } else if (keysChanged) {
            // Keys were already replaced on reload; preserve the QR
            // regeneration warning even though this retry failed transiently.
            _keyRotationNotice = WalletKeyRotation.recovered;
            notifyListeners();
          }
        }
        rethrow;
      } catch (_) {
        if (_sessionGeneration == generation && keysChanged) {
          _keyRotationNotice = WalletKeyRotation.recovered;
          notifyListeners();
        }
        rethrow;
      }
    }
  }

  /// Performs a read-only operation with the invoice key.
  ///
  /// The admin key is only sent when the instance rejects the invoice key for
  /// a read (403), which should not happen in LNbits 1.6/1.7. The fallback is
  /// limited to one attempt and logged without exposing any key material.
  Future<T> _readWithKeyFallback<T>(
    WalletInfo wallet,
    Future<T> Function(String key) operation,
  ) async {
    final invoiceKey = wallet.inKey.isEmpty ? wallet.adminKey : wallet.inKey;

    try {
      return await operation(invoiceKey);
    } on WalletException catch (e) {
      if (invoiceKey == wallet.adminKey ||
          e.apiError?.kind != ApiErrorKind.forbidden) {
        rethrow;
      }

      if (kDebugMode) {
        print('[WALLET_PROVIDER] Invoice key rejected for read, '
            'retrying with admin key');
      }
      return operation(wallet.adminKey);
    }
  }

  /// Refresh primary wallet balance and update state.
  ///
  /// A stale key triggers one automatic reload and retry.
  Future<void> refreshPrimaryBalance({
    required String serverUrl,
  }) async {
    final initialWallet = _primaryWallet;
    if (initialWallet == null) {
      print('[WALLET_PROVIDER] No primary wallet to update');
      return;
    }

    final generation = _sessionGeneration;
    var targetWalletId = initialWallet.id;
    _sessionServerUrl = serverUrl;

    try {
      print('[WALLET_PROVIDER] Refreshing balance...');

      final balance = await _withStaleKeyRecovery(
        (wallet) {
          targetWalletId = wallet.id;
          return _readWithKeyFallback(
            wallet,
            (key) => _walletService.getWalletBalance(
              serverUrl: serverUrl,
              walletId: wallet.id,
              apiKey: key,
            ),
          );
        },
      );

      if (_sessionGeneration != generation) return;
      final index = _wallets.indexWhere((w) => w.id == targetWalletId);
      if (index == -1) return;

      final target = _wallets[index];
      final updatedWallet = WalletInfo(
        id: target.id,
        name: target.name,
        adminKey: target.adminKey,
        inKey: target.inKey,
        balanceMsat: balance.balanceMsat,
      );

      _wallets[index] = updatedWallet;
      if (_primaryWallet?.id == targetWalletId) {
        _primaryWallet = updatedWallet;
      }

      notifyListeners();
      print('[WALLET_PROVIDER] Balance updated: ${balance.balanceFormatted}');
    } catch (e) {
      if (_sessionGeneration != generation) return;
      _error =
          'Error refreshing balance: ${e.toString().replaceFirst('WalletException: ', '')}';
      print('[WALLET_PROVIDER] Error refreshing balance: $_error');
      notifyListeners();
    }
  }

  /// Loads transactions for the primary wallet, recovering from a stale key
  /// once if necessary.
  Future<List<TransactionInfo>> getWalletTransactions({
    int? limit,
    int? offset,
  }) async {
    final serverUrl = _sessionServerUrl;
    if (serverUrl == null) {
      throw WalletException('No active session');
    }

    return _withStaleKeyRecovery(
      (wallet) => _readWithKeyFallback(
        wallet,
        (key) => _walletService.getWalletTransactions(
          serverUrl: serverUrl,
          walletId: wallet.id,
          apiKey: key,
          limit: limit,
          offset: offset,
        ),
      ),
    );
  }

  /// Change primary wallet and notify LNAddressProvider of wallet change
  Future<void> setPrimaryWallet(WalletInfo wallet, {String? serverUrl, String? username}) async {
    if (_wallets.contains(wallet)) {
      final previousWalletId = _primaryWallet?.id;
      _primaryWallet = wallet;
      print('[WALLET_PROVIDER] Primary wallet changed to: ${wallet.name}');
      
      if (serverUrl != null && username != null) {
        await _savePreferredWallet(serverUrl, username, wallet.id);
      }
      
      if (previousWalletId != wallet.id) {
        _onWalletChanged?.call(wallet.id);
      }
      
      notifyListeners();
    }
  }

  /// Create new wallet and add to list
  Future<bool> createWallet({
    required String serverUrl,
    required String authToken,
    required String walletName,
  }) async {
    _setLoading(true);
    _error = null;

    try {
      print('[WALLET_PROVIDER] Creating new wallet: $walletName');
      
      final newWallet = await _walletService.createWallet(
        serverUrl: serverUrl,
        authToken: authToken,
        walletName: walletName,
      );

      _wallets.add(newWallet);
      
      if (_wallets.length == 1) {
        _primaryWallet = newWallet;
      }

      notifyListeners();
      print('[WALLET_PROVIDER] Wallet created successfully: ${newWallet.name}');
      return true;
      
    } catch (e) {
      _error = e.toString().replaceFirst('WalletException: ', '');
      print('[WALLET_PROVIDER] Error creating wallet: $_error');
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Delete wallet with primary wallet reassignment if needed
  Future<bool> deleteWallet({
    required String serverUrl,
    required WalletInfo wallet,
  }) async {
    if (_wallets.length <= 1) {
      _error = 'Cannot delete the only wallet';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    _error = null;

    try {
      print('[WALLET_PROVIDER] Deleting wallet: ${wallet.name}');
      
      await _walletService.deleteWallet(
        serverUrl: serverUrl,
        walletId: wallet.id,
        adminKey: wallet.adminKey,
      );

      _wallets.removeWhere((w) => w.id == wallet.id);
      
      if (_primaryWallet?.id == wallet.id && _wallets.isNotEmpty) {
        _primaryWallet = _wallets.first;
        print('[WALLET_PROVIDER] New primary wallet: ${_primaryWallet!.name}');
      }

      notifyListeners();
      print('[WALLET_PROVIDER] Wallet deleted successfully');
      return true;
      
    } catch (e) {
      _error = e.toString().replaceFirst('WalletException: ', '');
      print('[WALLET_PROVIDER] Error deleting wallet: $_error');
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Clear current error state
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Reset provider state on logout
  void reset() {
    _sessionGeneration++;
    _wallets.clear();
    _primaryWallet = null;
    _isLoading = false;
    _isInitialized = false;
    _error = null;
    _sessionServerUrl = null;
    _sessionToken = null;
    _sessionUsername = null;
    _keyRotationNotice = null;
    notifyListeners();
    print('[WALLET_PROVIDER] Provider reset');
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  /// Debug information
  @override
  String toString() {
    return 'WalletProvider('
           'wallets: ${_wallets.length}, '
           'primary: ${_primaryWallet?.name}, '
           'isLoading: $_isLoading, '
           'isInitialized: $_isInitialized'
           ')';
  }
}