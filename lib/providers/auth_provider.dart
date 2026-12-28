import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/api/api_error.dart';
import '../services/auth_service.dart';
import '../providers/server_provider.dart';

export '../services/auth_service.dart'
    show
        LoginFailureReason,
        RecoveryAckResult,
        SessionEndReason,
        TwoFactorConfirmOutcome,
        TwoFactorConfirmResult,
        TwoFactorDisableOutcome,
        TwoFactorDisableResult,
        TwoFactorRecoveryCodesOutcome,
        TwoFactorRecoveryCodesResult,
        TwoFactorSetup,
        TwoFactorSetupResult,
        TwoFactorStatus,
        TwoFactorStatusOutcome,
        TwoFactorStatusResult;

class AuthProvider with ChangeNotifier {
  final AuthService _authService;
  
  AuthProvider(this._authService);

  bool _isLoading = false;
  int _loadingOwner = 0;
  bool _isLoggedIn = false;
  String? _errorMessage;
  ApiError? _apiError;
  LoginFailureReason? _failureReason;
  SessionData? _sessionData;
  SessionEndReason? _sessionEndReason;

  // Pending two-factor login state.
  String? _twoFactorChallenge;
  bool _twoFactorEnrollmentRequired = false;
  String? _twoFactorServerUrl;
  String? _twoFactorUsername;
  List<String>? _twoFactorRecoveryCodes;
  TwoFactorSetup? _twoFactorSetup;
  int _twoFactorAttemptCounter = 0;
  int? _activeTwoFactorAttemptId;
  
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _isLoggedIn;
  String? get errorMessage => _errorMessage;
  ApiError? get apiError => _apiError;
  LoginFailureReason? get failureReason => _failureReason;

  /// Set when a stored session was ended by the server (token revoked,
  /// account disabled). The login screen uses it to explain why.
  SessionEndReason? get sessionEndReason => _sessionEndReason;

  bool get requiresTwoFactor => _twoFactorChallenge != null;
  bool get twoFactorEnrollmentRequired => _twoFactorEnrollmentRequired;
  List<String>? get twoFactorRecoveryCodes => _twoFactorRecoveryCodes;
  TwoFactorSetup? get twoFactorSetup => _twoFactorSetup;
  int? get activeTwoFactorAttemptId => _activeTwoFactorAttemptId;
  SessionData? get sessionData => _sessionData;
  String? get currentUser => _sessionData?.username;
  String? get currentServer => _sessionData?.serverUrl;
  
  /// Initialize provider and restore existing session from secure storage
  Future<void> initialize() async {
    _setLoading(true);
    try {
      final session = await _authService.getSession();
      if (session != null) {
        print('[AUTH_PROVIDER] Session found, validating with server...');
        
        final validation = await _authService.validateSession(
          session.token,
          session.serverUrl,
        );

        if (validation.isRejected) {
          // The server no longer accepts this token. Keep wallet keys and other
          // local data; only the session is cleared.
          print('[AUTH_PROVIDER] Session rejected by server: ${validation.endReason}');
          _sessionEndReason = validation.endReason;
          await _authService.logout();
          _sessionData = null;
          _isLoggedIn = false;
        } else if (validation.isValid) {
          _sessionData = session;
          _isLoggedIn = true;
          if (kDebugMode) {
            print('[AUTH_PROVIDER] Session restored and validated for ${session.username}');
          }
        } else {
          // Unreachable: keep the session instead of logging the user out.
          _sessionData = session;
          _isLoggedIn = true;
          if (kDebugMode) {
            print('[AUTH_PROVIDER] Server unreachable, keeping local session for ${session.username}');
          }
        }
      } else {
        print('[AUTH_PROVIDER] No session found in storage');
      }
    } catch (e) {
      print('[AUTH_PROVIDER] Error initializing: $e');
      _errorMessage = 'Error initializing session';
      // Clear potentially corrupted session
      await _authService.logout();
      _sessionData = null;
      _isLoggedIn = false;
    } finally {
      _setLoading(false);
    }
  }
  
  /// Authenticate user and establish session with server fallback support
  Future<bool> login({
    required String username,
    required String password,
    required String serverUrl,
  }) async {
    if (_isLoading) return false;
    final attemptId = ++_twoFactorAttemptCounter;
    _setLoading(true);
    _clearError();
    _resetTwoFactorState();
    
    try {
      print('[AUTH_PROVIDER] Starting login for $username');
      
      final result = await _authService.login(
        serverUrl: serverUrl,
        username: username,
        password: password,
      );
      
      if (result.isSuccess) {
        await _authService.saveSession(
          token: result.token!,
          userId: result.userId!,
          serverUrl: result.serverUrl!,
          username: result.username!,
        );
        
        _sessionData = SessionData(
          token: result.token!,
          userId: result.userId!,
          serverUrl: result.serverUrl!,
          username: result.username!,
          loginTime: DateTime.now(),
        );
        
        _isLoggedIn = true;
        _sessionEndReason = null;
        print('[AUTH_PROVIDER] Successful login for $username');
        notifyListeners();
        return true;
      } else if (result.requiresTwoFactor) {
        _startTwoFactor(result, attemptId);
        print('[AUTH_PROVIDER] Login needs two-factor verification');
        notifyListeners();
        return false;
      } else {
        _errorMessage = result.error ?? 'Unknown error';
        _apiError = result.apiError;
        _failureReason = result.failureReason;
        print('[AUTH_PROVIDER] Login failed: ${_errorMessage}');
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Unexpected error: ${e.toString()}';
      _apiError = null;
      _failureReason = null;
      print('[AUTH_PROVIDER] Login error: $e');
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }
  
  /// Logout and clear all session data
  Future<void> logout() async {
    _setLoading(true);
    
    try {
      await _authService.logout();
      _sessionData = null;
      _isLoggedIn = false;
      _sessionEndReason = null;
      _clearError();
      print('[AUTH_PROVIDER] Successful logout');
    } catch (e) {
      print('[AUTH_PROVIDER] Logout error: $e');
    } finally {
      _setLoading(false);
    }
  }
  
  /// Check if session is still valid and handle expiration
  Future<bool> checkSession() async {
    try {
      final isActive = await _authService.isLoggedIn();
      if (!isActive && _isLoggedIn) {
        _sessionData = null;
        _isLoggedIn = false;
        notifyListeners();
      }
      return isActive;
    } catch (e) {
      print('[AUTH_PROVIDER] Error checking session: $e');
      return false;
    }
  }
  
  /// Create new user account with automatic session establishment
  Future<bool> signup({
    required String username,
    required String password,
    required String serverUrl,
  }) async {
    if (_isLoading) return false;
    final attemptId = ++_twoFactorAttemptCounter;
    _setLoading(true);
    _clearError();
    _resetTwoFactorState();
    
    try {
      print('[AUTH_PROVIDER] Starting signup for $username');
      
      final result = await _authService.signup(
        serverUrl: serverUrl,
        username: username,
        password: password,
      );
      
      if (result.isSuccess) {
        await _authService.saveSession(
          token: result.token!,
          userId: result.userId!,
          serverUrl: result.serverUrl!,
          username: result.username!,
        );
        
        _sessionData = SessionData(
          token: result.token!,
          userId: result.userId!,
          serverUrl: result.serverUrl!,
          username: result.username!,
          loginTime: DateTime.now(),
        );
        
        _isLoggedIn = true;
        _sessionEndReason = null;
        print('[AUTH_PROVIDER] Successful signup for $username');
        notifyListeners();
        return true;
      } else if (result.requiresTwoFactor) {
        _startTwoFactor(result, attemptId);
        print('[AUTH_PROVIDER] Signup needs two-factor verification');
        notifyListeners();
        return false;
      } else {
        _errorMessage = result.error ?? 'Unknown error';
        _apiError = result.apiError;
        _failureReason = result.failureReason;
        print('[AUTH_PROVIDER] Signup failed: ${_errorMessage}');
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Unexpected error: ${e.toString()}';
      _apiError = null;
      _failureReason = null;
      print('[AUTH_PROVIDER] Signup error: $e');
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Get friendly display name for current server using ServerProvider
  String getServerDisplayName(BuildContext context) {
    if (_sessionData?.serverUrl == null) return 'Not connected';
    
    try {
      final serverProvider = Provider.of<ServerProvider>(context, listen: false);
      return serverProvider.getServerDisplayName(_sessionData!.serverUrl);
    } catch (e) {
      return _sessionData!.serverUrl;
    }
  }
  
  /// Clear current error state
  void clearError() {
    _clearError();
    notifyListeners();
  }
  
  void _setLoading(bool loading) {
    if (_isLoading != loading) {
      _isLoading = loading;
      notifyListeners();
    }
  }

  int _beginLoading() {
    final token = ++_loadingOwner;
    _setLoading(true);
    return token;
  }

  void _endLoading(int token) {
    if (_loadingOwner == token) {
      _setLoading(false);
    }
  }
  
  void clearSessionEndReason() {
    _sessionEndReason = null;
    _apiError = null;
  }

  void _startTwoFactor(LoginResult result, int attemptId) {
    _activeTwoFactorAttemptId = attemptId;
    _twoFactorChallenge = result.challengeToken;
    _twoFactorEnrollmentRequired = result.enrollmentRequired;
    _twoFactorServerUrl = result.serverUrl;
    _twoFactorUsername = result.username;
    _twoFactorSetup = null;
    _errorMessage = null;
    _apiError = null;
    _failureReason = null;
  }

  void _resetTwoFactorState() {
    _activeTwoFactorAttemptId = null;
    _twoFactorChallenge = null;
    _twoFactorEnrollmentRequired = false;
    _twoFactorServerUrl = null;
    _twoFactorUsername = null;
    _twoFactorSetup = null;
  }

  /// Loads the TOTP secret/URI needed for mandatory first-time enrollment.
  Future<TwoFactorSetup?> prepareTwoFactorEnrollment() async {
    final challenge = _twoFactorChallenge;
    final serverUrl = _twoFactorServerUrl;
    final attemptId = _activeTwoFactorAttemptId;
    if (challenge == null || serverUrl == null) {
      _failureReason = LoginFailureReason.twoFactorChallengeExpired;
      _errorMessage = 'Two-factor challenge expired. Please sign in again.';
      notifyListeners();
      return null;
    }

    final loadingToken = _beginLoading();
    _clearError();
    try {
      final result = await _authService.beginTwoFactorEnrollment(
        challenge,
        serverUrl,
      );
      if (_activeTwoFactorAttemptId != attemptId) return null;
      if (result.challengeExpired) {
        _resetTwoFactorState();
        _failureReason = LoginFailureReason.twoFactorChallengeExpired;
        _errorMessage = 'Two-factor challenge expired. Please sign in again.';
        notifyListeners();
        return null;
      }
      _twoFactorSetup = result.setup;
      if (_twoFactorSetup == null) {
        _failureReason = LoginFailureReason.twoFactorEnrollmentFailed;
        _errorMessage = 'Could not start two-factor enrollment';
      }
      notifyListeners();
      return _twoFactorSetup;
    } catch (e) {
      if (_activeTwoFactorAttemptId != attemptId) return null;
      _twoFactorSetup = null;
      _failureReason = LoginFailureReason.twoFactorEnrollmentFailed;
      _errorMessage = 'Could not start two-factor enrollment';
      notifyListeners();
      return null;
    } finally {
      _endLoading(loadingToken);
    }
  }

  /// Verifies the TOTP or recovery code and establishes the real session.
  Future<bool> completeTwoFactor(String code) async {
    final challenge = _twoFactorChallenge;
    final serverUrl = _twoFactorServerUrl;
    final username = _twoFactorUsername;
    final attemptId = _activeTwoFactorAttemptId;
    if (challenge == null || serverUrl == null || username == null) {
      _failureReason = LoginFailureReason.twoFactorChallengeExpired;
      _errorMessage = 'Two-factor challenge expired. Please sign in again.';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    _clearError();
    try {
      final result = await _authService.verifyTwoFactor(
        challengeToken: challenge,
        serverUrl: serverUrl,
        username: username,
        code: code,
        enroll: _twoFactorEnrollmentRequired,
      );

      if (_activeTwoFactorAttemptId != attemptId) {
        return false;
      }

      if (result.isSuccess) {
        await _authService.saveSession(
          token: result.token!,
          userId: result.userId!,
          serverUrl: result.serverUrl!,
          username: result.username!,
        );
        _sessionData = SessionData(
          token: result.token!,
          userId: result.userId!,
          serverUrl: result.serverUrl!,
          username: result.username!,
          loginTime: DateTime.now(),
        );
        _isLoggedIn = true;
        _sessionEndReason = null;
        _twoFactorRecoveryCodes = result.recoveryCodes;
        // Clear every ephemeral 2FA field (including the raw TOTP secret/URI).
        _resetTwoFactorState();
        notifyListeners();
        return true;
      }

      if (result.failureReason ==
          LoginFailureReason.twoFactorChallengeExpired) {
        _resetTwoFactorState();
      }
      _errorMessage = result.error ?? 'Invalid verification code';
      _apiError = result.apiError;
      _failureReason = result.failureReason ??
          (result.apiError == null
              ? LoginFailureReason.twoFactorInvalidCode
              : null);
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Unexpected error: ${e.toString()}';
      _apiError = null;
      _failureReason = null;
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Tells the server that the recovery codes were shown and stored.
  Future<RecoveryAckResult> acknowledgeTwoFactorRecovery() async {
    final session = _sessionData;
    if (session == null) return RecoveryAckResult.authRejected;
    return _authService.acknowledgeRecoveryCodes(
      session.token,
      session.serverUrl,
    );
  }

  void clearTwoFactorRecoveryCodes() {
    _twoFactorRecoveryCodes = null;
  }

  /// Cancels a pending two-factor login and returns to the login form.
  /// When [attemptId] is provided, only cancels if that attempt still owns
  /// the active challenge.
  void cancelTwoFactor({int? attemptId}) {
    if (attemptId != null && attemptId != _activeTwoFactorAttemptId) {
      return;
    }
    // Detach any in-flight enrollment setup so its finally block cannot clear
    // a newer operation's loading state and the login form is immediately usable.
    _loadingOwner++;
    _isLoading = false;
    _resetTwoFactorState();
    _clearError();
    notifyListeners();
  }

  /// Replaces the active session token in memory and secure storage without
  /// touching wallet keys or unrelated local preferences.
  Future<void> _replaceSessionToken(String newToken) async {
    final session = _sessionData;
    if (session == null) return;
    await _authService.saveSession(
      token: newToken,
      userId: session.userId,
      serverUrl: session.serverUrl,
      username: session.username,
    );
    _sessionData = SessionData(
      token: newToken,
      userId: session.userId,
      serverUrl: session.serverUrl,
      username: session.username,
      loginTime: DateTime.now(),
    );
    notifyListeners();
  }

  /// Fetches the 2FA status for the current authenticated session.
  Future<TwoFactorStatusResult> fetchTwoFactorStatus() async {
    final session = _sessionData;
    if (session == null) {
      return const TwoFactorStatusResult.authRejected(null);
    }
    return _authService.getTwoFactorStatus(session.token, session.serverUrl);
  }

  /// Refreshes the authenticated session's `auth_time` (and `mfa_time` when
  /// [totpCode] is supplied) so LNbits accepts sensitive 2FA changes without
  /// logging the user out.
  ///
  /// Never clears the active session on wrong password, wrong code, or network
  /// errors.
  Future<ReauthResult> reauthenticateForSecurity({
    required String password,
    String? totpCode,
  }) async {
    final session = _sessionData;
    if (session == null) {
      return const ReauthResult.failed();
    }

    final loginResult = await _authService.login(
      serverUrl: session.serverUrl,
      username: session.username,
      password: password,
    );

    if (loginResult.isSuccess && loginResult.token != null) {
      await _replaceSessionToken(loginResult.token!);
      return const ReauthResult.success();
    }

    if (loginResult.requiresTwoFactor && loginResult.challengeToken != null) {
      final code = totpCode?.trim() ?? '';
      if (code.isEmpty) {
        return const ReauthResult.twoFactorCodeRequired();
      }
      final verifyResult = await _authService.verifyTwoFactor(
        challengeToken: loginResult.challengeToken!,
        serverUrl: session.serverUrl,
        username: session.username,
        code: code,
        enroll: false,
      );
      if (verifyResult.isSuccess && verifyResult.token != null) {
        await _replaceSessionToken(verifyResult.token!);
        return const ReauthResult.success();
      }
      if (verifyResult.failureReason ==
          LoginFailureReason.twoFactorInvalidCode) {
        return const ReauthResult.invalidTwoFactorCode();
      }
      return ReauthResult.failed(apiError: verifyResult.apiError);
    }

    if (loginResult.apiError?.kind == ApiErrorKind.unauthenticated) {
      return const ReauthResult.invalidPassword();
    }
    return ReauthResult.failed(apiError: loginResult.apiError);
  }

  /// Starts voluntary TOTP enrollment for the current authenticated session.
  Future<TwoFactorSetupResult> startAuthenticatedTwoFactorSetup() async {
    final session = _sessionData;
    if (session == null) {
      return const TwoFactorSetupResult.expired();
    }
    return _authService.beginAuthenticatedTwoFactorSetup(
      session.token,
      session.serverUrl,
    );
  }

  /// Confirms voluntary TOTP enrollment and persists the rotated JWT returned
  /// by LNbits immediately so the current session stays valid.
  Future<TwoFactorConfirmResult> confirmAuthenticatedTwoFactor(
    String code,
  ) async {
    final session = _sessionData;
    if (session == null) {
      return const TwoFactorConfirmResult.failed(null);
    }
    final result = await _authService.confirmAuthenticatedTwoFactor(
      token: session.token,
      serverUrl: session.serverUrl,
      code: code,
    );
    if (result.outcome == TwoFactorConfirmOutcome.success &&
        result.token != null) {
      await _replaceSessionToken(result.token!);
    }
    return result;
  }

  /// Regenerates 10 recovery codes for the current authenticated session.
  Future<TwoFactorRecoveryCodesResult> regenerateTwoFactorRecoveryCodes() async {
    final session = _sessionData;
    if (session == null) {
      return const TwoFactorRecoveryCodesResult.authRejected(null);
    }
    return _authService.regenerateTwoFactorRecoveryCodes(
      session.token,
      session.serverUrl,
    );
  }

  /// Disables 2FA and persists the rotated JWT returned by LNbits immediately.
  Future<TwoFactorDisableResult> disableTwoFactor() async {
    final session = _sessionData;
    if (session == null) {
      return const TwoFactorDisableResult.authRejected(null);
    }
    final result = await _authService.disableTwoFactor(
      session.token,
      session.serverUrl,
    );
    if (result.outcome == TwoFactorDisableOutcome.success &&
        result.token != null) {
      await _replaceSessionToken(result.token!);
    }
    return result;
  }

  void _clearError() {
    _errorMessage = null;
    _apiError = null;
    _failureReason = null;
  }
}

enum ReauthOutcome {
  success,
  invalidPassword,
  twoFactorCodeRequired,
  invalidTwoFactorCode,
  failed,
}

class ReauthResult {
  final ReauthOutcome outcome;
  final ApiError? apiError;

  const ReauthResult.success()
      : outcome = ReauthOutcome.success,
        apiError = null;

  const ReauthResult.invalidPassword()
      : outcome = ReauthOutcome.invalidPassword,
        apiError = null;

  const ReauthResult.twoFactorCodeRequired()
      : outcome = ReauthOutcome.twoFactorCodeRequired,
        apiError = null;

  const ReauthResult.invalidTwoFactorCode()
      : outcome = ReauthOutcome.invalidTwoFactorCode,
        apiError = null;

  const ReauthResult.failed({this.apiError}) : outcome = ReauthOutcome.failed;
}

/// Factory for creating AuthProvider with proper dependency injection
class AuthProviderFactory {
  static AuthProvider create() {
    return AuthProvider(AuthService());
  }
}