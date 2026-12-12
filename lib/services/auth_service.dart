import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/api/api_error.dart';
import '../core/utils/proxy_config.dart';
import 'app_info_service.dart';

void _debugLog(String message) {
  if (kDebugMode) {
    print(message);
  }
}

class AuthService {
  final Dio _dio;
  final FlutterSecureStorage _storage;
  
  /// [dio] lets tests inject a client with a mocked adapter.
  AuthService({Dio? dio, FlutterSecureStorage? storage})
    : _dio = dio ?? Dio(),
      _storage = storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          ) {
    _configureDio();
  }

  void _configureDio() {
    _dio.options.connectTimeout = const Duration(seconds: 15);
    _dio.options.receiveTimeout = const Duration(seconds: 15);
    _dio.options.headers['Content-Type'] = 'application/json';
    _dio.options.headers['User-Agent'] = AppInfoService.getUserAgent();
    _dio.options.followRedirects = false;
    _dio.options.validateStatus = (status) {
      return status != null && status >= 200 && status < 400;
    };
    
    ProxyConfig.configureProxy(_dio, enableLogging: true);
    
    if (ProxyConfig.hasSystemProxy()) {
      _debugLog('[AUTH_SERVICE] System proxy detected - using automatic configuration');
    }
  }

  /// Login with traditional LNBits username and password
  Future<LoginResult> login({
    required String serverUrl,
    required String username, 
    required String password,
  }) async {
    try {
      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }
      
      _debugLog('[AUTH_SERVICE] Starting login - Server: $baseUrl');
      _debugLog('[AUTH_SERVICE] User: $username');

      // Check server connectivity before attempting auth
      try {
        await _dio.get('$baseUrl/api/v1/wallets');
        _debugLog('[AUTH_SERVICE] LNBits server reachable');
      } on DioException catch (e) {
        _debugLog('[AUTH_SERVICE] Connectivity error: ${e.message}');
        if (e.type == DioExceptionType.connectionTimeout || 
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError) {
          return LoginResult.error('Server unavailable. Check URL');
        }
      }

      // OAuth2 Password Bearer authentication endpoints.
      // `/api/v1/auth` is the username/password endpoint and must be tried
      // first: `/api/v1/auth/usr` is user-id-only login and answers 403 on
      // servers where that method is disabled (LNbits >= 1.7 default).
      final loginEndpoints = [
        '/api/v1/auth',                 // Username + password (canonical)
        '/usermanager/api/v1/auth',     // User management endpoint
        '/api/v1/auth/login',           // OAuth2 style fallback
        '/api/v1/auth/usr',             // User ID only (usually disabled)
        '/auth/login',                  // Direct login fallback
        '/login',                       // Web login fallback
      ];

      ApiError? canonicalError;
      ApiError? lastError;

      for (String endpoint in loginEndpoints) {
        try {
          _debugLog('[AUTH_SERVICE] Trying endpoint: $baseUrl$endpoint');
          
          // Prepare auth data based on endpoint requirements
          Map<String, dynamic> authData;
          String contentType = 'application/json';
          
          if (endpoint.contains('/auth/usr')) {
            // /api/v1/auth/usr uses 'usr' instead of 'username'
            authData = {
              'usr': username,
              'password': password,
            };
          } else if (endpoint.contains('/auth/login')) {
            authData = {
              'username': username,
              'password': password,
              'grant_type': 'password',
            };
            contentType = 'application/x-www-form-urlencoded';
          } else if (endpoint.contains('/usermanager')) {
            authData = {
              'username': username,
              'password': password,
            };
          } else {
            authData = {
              'username': username,
              'password': password,
            };
          }
          
          dynamic requestData;
          if (contentType == 'application/x-www-form-urlencoded') {
            requestData = authData.entries
                .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value.toString())}')
                .join('&');
          } else {
            requestData = authData;
          }
          
          final response = await _dio.post(
            '$baseUrl$endpoint',
            data: requestData,
            options: Options(
              headers: {
                'Content-Type': contentType,
              },
            ),
          );

          if (response.statusCode == 200 && response.data != null) {
            _debugLog('[AUTH_SERVICE] Login successful at $endpoint');
            return _processLoginResponse(response.data, baseUrl, username);
          }
        } on DioException catch (e) {
          final statusCode = e.response?.statusCode;
          final apiError = ApiError.fromDio(e, endpoint: '$baseUrl$endpoint');
          _debugLog('[AUTH_SERVICE] Error at $endpoint: ${apiError.kind.name}');

          if (endpoint == '/api/v1/auth') canonicalError = apiError;
          lastError = apiError;

          // Throttling is definitive; do not keep hammering the server.
          if (statusCode == 429) {
            return LoginResult.error(
              apiError.fallbackMessage,
              apiError: apiError,
            );
          }

          // Keep probing the remaining endpoints. A 403/404 here can just mean
          // "this alternative login method is not available on this server".
          continue;
        }
      }

      // Prefer the verdict of the canonical username/password endpoint.
      final error = canonicalError ?? lastError;
      if (error != null) {
        return LoginResult.error(error.fallbackMessage, apiError: error);
      }
      return LoginResult.error('Invalid username or password');

    } on DioException catch (e) {
      return _loginError(e);
    } catch (e) {
      return LoginResult.error('Unexpected error: ${e.toString()}');
    }
  }

  LoginResult _processLoginResponse(dynamic data, String serverUrl, String username) {
    try {
      _debugLog('[AUTH_SERVICE] Processing login response');
      
      String? accessToken;
      String? userId;
      
      if (data is Map<String, dynamic>) {
        // Search for token in possible fields (priority order for LNBits)
        accessToken = data['admin_key'] ??
                     data['adminkey'] ??
                     data['access_token'] ?? 
                     data['token'] ?? 
                     data['api_key'] ??
                     data['key'] ??
                     data['invoice_key'];
        
        userId = data['user_id'] ?? 
                data['id'] ?? 
                data['usr'] ??
                data['wallet_id'];
      }

      if (accessToken != null && accessToken.isNotEmpty) {
        return LoginResult.success(
          token: accessToken,
          userId: userId ?? username,
          serverUrl: serverUrl,
          username: username,
        );
      }

      // Fallback: create basic session if server responds but no token
      if (data != null) {
        return LoginResult.success(
          token: 'session_${DateTime.now().millisecondsSinceEpoch}',
          userId: username,
          serverUrl: serverUrl,
          username: username,
        );
      }

      return LoginResult.error('Invalid server response');

    } catch (e) {
      return LoginResult.error('Error processing server response');
    }
  }

  LoginResult _loginError(DioException e) {
    final apiError = ApiError.fromDio(
      e,
      endpoint: e.requestOptions.path,
    );
    _debugLog('[AUTH_SERVICE] $apiError');
    return LoginResult.error(apiError.fallbackMessage, apiError: apiError);
  }

  Future<void> saveSession({
    required String token,
    required String userId,
    required String serverUrl,
    required String username,
  }) async {
    final now = DateTime.now();
    final expiryTime = now.add(const Duration(days: 5));
    
    await Future.wait([
      _storage.write(key: 'auth_token', value: token),
      _storage.write(key: 'user_id', value: userId),
      _storage.write(key: 'server_url', value: serverUrl),
      _storage.write(key: 'username', value: username),
      _storage.write(key: 'login_time', value: now.toIso8601String()),
      _storage.write(key: 'session_expires', value: expiryTime.toIso8601String()),
    ]);
    
    _debugLog('[AUTH_SERVICE] Session saved with 5-day expiry: ${expiryTime.toIso8601String()}');
  }

  /// Get session data with optimized parallel reads and expiry check
  Future<SessionData?> getSession() async {
    try {
      // Check token first for early return
      final token = await _storage.read(key: 'auth_token');
      if (token == null) return null;

      // Read all remaining values in parallel
      final results = await Future.wait([
        _storage.read(key: 'user_id'),
        _storage.read(key: 'server_url'),
        _storage.read(key: 'username'),
        _storage.read(key: 'login_time'),
        _storage.read(key: 'session_expires'),
      ]);

      // Check if session has expired locally
      if (results[4] != null) {
        final expiryTime = DateTime.parse(results[4]!);
        if (DateTime.now().isAfter(expiryTime)) {
          _debugLog('[AUTH_SERVICE] Session expired locally, clearing storage');
          await logout();
          return null;
        }
      }

      return SessionData(
        token: token,
        userId: results[0] ?? '',
        serverUrl: results[1] ?? '',
        username: results[2] ?? '',
        loginTime: results[3] != null ? DateTime.parse(results[3]!) : DateTime.now(),
      );
    } catch (e) {
      _debugLog('[AUTH_SERVICE] Error getting session: $e');
      return null;
    }
  }

  /// Create new user account in LNBits
  Future<LoginResult> signup({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    try {
      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }
      
      _debugLog('[AUTH_SERVICE] Starting signup - Server: $baseUrl');
      _debugLog('[AUTH_SERVICE] User: $username');

      try {
        await _dio.get('$baseUrl/api/v1/wallets');
        _debugLog('[AUTH_SERVICE] LNBits server reachable');
      } on DioException catch (e) {
        _debugLog('[AUTH_SERVICE] Connectivity error: ${e.message}');
        if (e.type == DioExceptionType.connectionTimeout || 
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError) {
          return LoginResult.error('Server unavailable. Check URL');
        }
      }

      // Try multiple signup methods
      return await _trySignupMethods(baseUrl, username, password, serverUrl);

    } on DioException catch (e) {
      return _loginError(e);
    } catch (e) {
      return LoginResult.error('Unexpected error: ${e.toString()}');
    }
  }

  /// Try user creation with multiple endpoint fallbacks
  Future<LoginResult> _trySignupMethods(
    String baseUrl, 
    String username, 
    String password,
    String serverUrl,
  ) async {
    _debugLog('[AUTH_SERVICE] Creating user with username and password...');
    
    // Possible endpoints for user creation
    final endpoints = [
      {
        'url': '$baseUrl/api/v1/auth/register',
        'data': {'username': username, 'password': password, 'password_repeat': password},
        'name': 'Auth Register'
      },
      {
        'url': '$baseUrl/api/v1/auth/signup',
        'data': {'username': username, 'password': password},
        'name': 'Auth Signup'
      },
      {
        'url': '$baseUrl/usermanager/api/v1/users',
        'data': {'username': username, 'password': password},
        'name': 'User Manager'
      },
      {
        'url': '$baseUrl/api/v1/auth/usr',
        'data': {'usr': username, 'password': password, 'wallet_name': username},
        'name': 'Auth USR'
      },
      {
        'url': '$baseUrl/api/v1/users',
        'data': {'username': username, 'password': password},
        'name': 'Users API'
      },
    ];
    
    ApiError? canonicalError;
    ApiError? lastError;

    for (int i = 0; i < endpoints.length; i++) {
      final endpoint = endpoints[i];
      final isCanonicalRegister =
          (endpoint['url'] as String).endsWith('/api/v1/auth/register');
      
      try {
        _debugLog('[AUTH_SERVICE] Trying method ${i + 1}: ${endpoint['name']}');
        _debugLog('[AUTH_SERVICE] URL: ${endpoint['url']}');
        
        final response = await _dio.post(
          endpoint['url'] as String,
          data: endpoint['data'],
          options: Options(
            contentType: 'application/json',
          ),
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          _debugLog('[AUTH_SERVICE] User created successfully with ${endpoint['name']}: ${response.statusCode}');
          return _processSignupResponse(response.data, serverUrl, username);
        } else {
          _debugLog('[AUTH_SERVICE] ${endpoint['name']} - Unexpected status: ${response.statusCode}');
          final responseError = ApiError(
            ApiErrorKind.serverError,
            statusCode: response.statusCode,
            endpoint: endpoint['url'] as String,
          );
          lastError = responseError;
          if (isCanonicalRegister) {
            return LoginResult.error(
              responseError.fallbackMessage,
              apiError: responseError,
            );
          }
        }
        
      } on DioException catch (e) {
        final statusCode = e.response?.statusCode;
        final apiError = ApiError.fromDio(
          e,
          endpoint: endpoint['url'] as String,
        );

        _debugLog('[AUTH_SERVICE] ${endpoint['name']} failed: ${apiError.kind.name}');

        // `/api/v1/auth/register` is canonical. Only a missing route (404/405)
        // justifies probing legacy endpoints: any other answer (registration
        // disabled, method disabled, validation, throttling) is definitive and
        // must not be replaced by a later fallback's error.
        if (isCanonicalRegister &&
            statusCode != null &&
            statusCode != 404 &&
            statusCode != 405) {
          _debugLog('[AUTH_SERVICE] Canonical register rejected; stopping signup fallbacks');
          return LoginResult.error(
            apiError.fallbackMessage,
            apiError: apiError,
          );
        }

        // Public registration disabled is a definitive server policy answer.
        if (apiError.kind == ApiErrorKind.registrationDisabled) {
          return LoginResult.error(
            apiError.fallbackMessage,
            apiError: apiError,
          );
        }

        if (isCanonicalRegister) {
          canonicalError = apiError;
        }
        lastError = apiError;

        // Do not keep hammering a throttled server.
        if (statusCode == 429) {
          return LoginResult.error(
            apiError.fallbackMessage,
            apiError: apiError,
          );
        }

        continue;
        
      } catch (e) {
        _debugLog('[AUTH_SERVICE] ${endpoint['name']} unexpected error: $e');
        continue;
      }
    }
    
    _debugLog('[AUTH_SERVICE] All signup endpoints failed');
    final error = canonicalError ?? lastError;
    if (error != null) {
      return LoginResult.error(error.fallbackMessage, apiError: error);
    }
    return LoginResult.error(
      'Could not create account. Server does not allow public registration.',
    );
  }

  LoginResult _processSignupResponse(dynamic data, String serverUrl, String username) {
    try {
      _debugLog('[AUTH_SERVICE] Processing signup response');
      
      String? accessToken;
      String? userId;
      
      if (data is Map<String, dynamic>) {
        // Search for token in possible fields (priority order for LNBits)
        accessToken = data['admin_key'] ??
                     data['adminkey'] ??
                     data['access_token'] ?? 
                     data['token'] ?? 
                     data['api_key'] ??
                     data['key'] ??
                     data['invoice_key'];
        
        userId = data['id'] ?? 
                data['user_id'] ?? 
                data['usr'] ??
                data['wallet_id'];
      }

      if (accessToken != null && accessToken.isNotEmpty) {
        return LoginResult.success(
          token: accessToken,
          userId: userId ?? username,
          serverUrl: serverUrl,
          username: username,
        );
      }

      // Fallback: create basic session for new user
      if (data != null) {
        return LoginResult.success(
          token: 'new_user_${DateTime.now().millisecondsSinceEpoch}',
          userId: userId ?? username,
          serverUrl: serverUrl,
          username: username,
        );
      }

      return LoginResult.error('Invalid server response');

    } catch (e) {
      return LoginResult.error('Error processing server response');
    }
  }

  Future<void> logout() async {
    await _storage.deleteAll();
  }

  Future<bool> isLoggedIn() async {
    try {
      final session = await getSession();
      return session != null;
    } catch (e) {
      return false;
    }
  }

  /// Validate session token with server
  /// Returns true if valid, false if explicitly rejected (401/403/422), null if unreachable
  Future<bool?> validateSession(String token, String serverUrl) async {
    try {
      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }

      _debugLog('[AUTH_SERVICE] Validating session with server: $baseUrl');

      final response = await _dio.get(
        '$baseUrl/api/v1/auth',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'X-API-KEY': token,
          },
        ),
      );

      _debugLog('[AUTH_SERVICE] Session validation result: true (${response.statusCode})');
      return true;

    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse) {
        final statusCode = e.response?.statusCode;
        if (statusCode == 401 || statusCode == 403 || statusCode == 422) {
          _debugLog('[AUTH_SERVICE] Session rejected by server: $statusCode');
          return false;
        }
        _debugLog('[AUTH_SERVICE] Session validation server error: $statusCode - ${e.message}');
        return null;
      }
      _debugLog('[AUTH_SERVICE] Session validation network error: ${e.type} - ${e.message}');
      return null;
    } catch (e) {
      _debugLog('[AUTH_SERVICE] Session validation unknown error: $e');
      return null;
    }
  }
}

class LoginResult {
  final bool isSuccess;
  final String? token;
  final String? userId;
  final String? serverUrl;
  final String? username;
  final String? error;
  final ApiError? apiError;

  LoginResult._({
    required this.isSuccess,
    this.token,
    this.userId,
    this.serverUrl,
    this.username,
    this.error,
    this.apiError,
  });

  factory LoginResult.success({
    required String token,
    required String userId,
    required String serverUrl,
    required String username,
  }) {
    return LoginResult._(
      isSuccess: true,
      token: token,
      userId: userId,
      serverUrl: serverUrl,
      username: username,
    );
  }

  factory LoginResult.error(String error, {ApiError? apiError}) {
    return LoginResult._(
      isSuccess: false,
      error: error,
      apiError: apiError,
    );
  }
}

class SessionData {
  final String token;
  final String userId;
  final String serverUrl;
  final String username;
  final DateTime loginTime;

  SessionData({
    required this.token,
    required this.userId,
    required this.serverUrl,
    required this.username,
    required this.loginTime,
  });
}