import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/api/api_error.dart';
import '../services/auth_service.dart';
import '../providers/server_provider.dart';

export '../services/auth_service.dart'
    show LoginFailureReason, SessionEndReason;

class AuthProvider with ChangeNotifier {
  final AuthService _authService;
  
  AuthProvider(this._authService);

  bool _isLoading = false;
  bool _isLoggedIn = false;
  String? _errorMessage;
  ApiError? _apiError;
  LoginFailureReason? _failureReason;
  SessionData? _sessionData;
  SessionEndReason? _sessionEndReason;
  
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _isLoggedIn;
  String? get errorMessage => _errorMessage;
  ApiError? get apiError => _apiError;
  LoginFailureReason? get failureReason => _failureReason;

  /// Set when a stored session was ended by the server (token revoked,
  /// account disabled). The login screen uses it to explain why.
  SessionEndReason? get sessionEndReason => _sessionEndReason;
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
    _setLoading(true);
    _clearError();
    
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
    _setLoading(true);
    _clearError();
    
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
  
  void clearSessionEndReason() {
    _sessionEndReason = null;
    _apiError = null;
  }

  void _clearError() {
    _errorMessage = null;
    _apiError = null;
    _failureReason = null;
  }
}

/// Factory for creating AuthProvider with proper dependency injection
class AuthProviderFactory {
  static AuthProvider create() {
    return AuthProvider(AuthService());
  }
}