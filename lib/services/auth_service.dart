import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/api/api_client.dart';
import '../core/api/api_error.dart';

void _debugLog(String message) {
  if (kDebugMode) {
    print(message);
  }
}

/// Extracts the `two_factor_challenge` value from `set-cookie` headers.
///
/// Cookies may arrive folded into a single header separated by commas, so the
/// value is matched by name instead of splitting the header blindly.
String? extractTwoFactorChallengeToken(List<String>? setCookieHeaders) {
  if (setCookieHeaders == null) return null;
  final joined = setCookieHeaders.join(', ');
  final match = RegExp(
    r'(?:^|[;,])\s*two_factor_challenge=([^;,?\s]+)',
  ).firstMatch(joined);
  return match?.group(1);
}

class AuthService {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  /// [client] or [dio] lets tests inject a mocked HTTP client.
  AuthService({
    ApiClient? client,
    Dio? dio,
    FlutterSecureStorage? storage,
  })  : _dio = dio ??
            (client ??
                    ApiClient(
                      connectTimeout: const Duration(seconds: 15),
                      followRedirects: false,
                      acceptRedirectsAsSuccess: true,
                    ))
                .dio,
        _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  String _baseUrlOf(String serverUrl) {
    var baseUrl = serverUrl.trim();
    final lower = baseUrl.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      baseUrl = 'https://$baseUrl';
    }
    // A trailing `https://host///` would otherwise produce `host///api/...`.
    return baseUrl.replaceFirst(RegExp(r'/+$'), '');
  }

  /// Login with traditional LNBits username and password
  Future<LoginResult> login({
    required String serverUrl,
    required String username, 
    required String password,
  }) async {
    try {
      final baseUrl = _baseUrlOf(serverUrl);
      
      _debugLog('[AUTH_SERVICE] Starting login - Server: $baseUrl');
      _debugLog('[AUTH_SERVICE] User: $username');

      // LNbits 1.6.x and 1.7.x expose username/password login only here.
      // `/api/v1/auth/usr` is user-id-only and returns 403 by default in 1.7.
      final response = await _dio.post(
        '$baseUrl/api/v1/auth',
        data: <String, dynamic>{
          'username': username,
          'password': password,
        },
        options: Options(contentType: 'application/json'),
      );

      // Redirects are not a login: a 3xx (http -> https, apex -> www, a proxy
      // notice) must never reach `_processLoginResponse`.
      if (response.statusCode != 200) {
        _debugLog(
          '[AUTH_SERVICE] Login returned HTTP ${response.statusCode}; '
          'treating as failure',
        );
        final apiError = ApiError.fromResponse(
          response.statusCode,
          response.data,
          endpoint: '$baseUrl/api/v1/auth',
        );
        return LoginResult.error(
          apiError.fallbackMessage,
          apiError: apiError,
        );
      }

      if (response.data == null) {
        return LoginResult.error(
          'The server did not return an access token.',
          failureReason: LoginFailureReason.noToken,
        );
      }

      if (_isTwoFactorRequired(response.data)) {
        return _twoFactorResult(response, baseUrl, username);
      }

      _debugLog('[AUTH_SERVICE] Login response received');
      return _processLoginResponse(response.data, baseUrl, username);

    } on DioException catch (e) {
      return _loginError(e);
    } catch (e) {
      _debugLog('[AUTH_SERVICE] Unexpected login error: $e');
      return LoginResult.error('Unexpected error: ${e.toString()}');
    }
  }

  bool _isTwoFactorRequired(dynamic data) {
    return data is Map &&
        (data['two_factor_required'] == true ||
            data['enrollment_required'] == true);
  }

  LoginResult _twoFactorResult(
    Response<dynamic> response,
    String serverUrl,
    String username,
  ) {
    final challenge = _extractChallengeToken(response);
    if (challenge == null) {
      _debugLog('[AUTH_SERVICE] 2FA challenge cookie missing');
      return LoginResult.error(
        'Two-factor challenge missing',
        failureReason: LoginFailureReason.twoFactorChallengeMissing,
      );
    }

    final data = response.data;
    final enrollmentRequired =
        data is Map && data['enrollment_required'] == true;

    _debugLog('[AUTH_SERVICE] Two-factor required '
        '(enrollment=$enrollmentRequired)');

    return LoginResult.twoFactorRequired(
      challengeToken: challenge,
      enrollmentRequired: enrollmentRequired,
      serverUrl: serverUrl,
      username: username,
    );
  }

  /// Reads the `two_factor_challenge` cookie set by the first-factor login.
  ///
  /// Cookies may arrive folded into a single header separated by commas, so
  /// the value is matched by name instead of splitting the header blindly.
  ///
  /// Note on Flutter Web: browser-managed `HttpOnly` challenge cookies with
  /// `withCredentials` require credentialed CORS
  /// (`Access-Control-Allow-Credentials: true` with an explicit origin) on the
  /// LNbits server, which the client does not control. Web 2FA is out of scope
  /// for the Android-first release.
  String? _extractChallengeToken(Response<dynamic> response) {
    return extractTwoFactorChallengeToken(response.headers['set-cookie']);
  }

  /// Starts TOTP enrollment for an account that must configure 2FA.
  Future<TwoFactorSetupResult> beginTwoFactorEnrollment(
    String challengeToken,
    String serverUrl,
  ) async {
    try {
      final baseUrl = _baseUrlOf(serverUrl);
      final response = await _dio.post(
        '$baseUrl/api/v1/auth/2fa/setup',
        data: const <String, dynamic>{},
        options: Options(
          headers: {'Authorization': 'Bearer $challengeToken'},
        ),
      );

      if (response.statusCode != 200) {
        _debugLog(
          '[AUTH_SERVICE] 2FA setup returned HTTP ${response.statusCode}',
        );
        return const TwoFactorSetupResult.failed();
      }

      final data = response.data;
      if (data is! Map) return const TwoFactorSetupResult.failed();
      final secret = data['secret']?.toString();
      final uri = data['uri']?.toString();
      if (secret == null || secret.isEmpty || uri == null || uri.isEmpty) {
        return const TwoFactorSetupResult.failed();
      }
      return TwoFactorSetupResult.success(
        TwoFactorSetup(secret: secret, uri: uri),
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      _debugLog('[AUTH_SERVICE] 2FA setup failed: $statusCode');
      if (statusCode == 401) {
        return const TwoFactorSetupResult.expired();
      }
      return const TwoFactorSetupResult.failed();
    } catch (e) {
      _debugLog('[AUTH_SERVICE] 2FA setup unexpected error: $e');
      return const TwoFactorSetupResult.failed();
    }
  }

  /// Marks the recovery codes as saved after the user has stored them.
  /// Required by LNbits before an operator can make 2FA mandatory.
  ///
  /// LNbits requires recent authentication (120 s by default) for this
  /// endpoint, so a 401/403 is reported distinctly as
  /// [RecoveryAckResult.authRejected] instead of a retryable network failure.
  Future<RecoveryAckResult> acknowledgeRecoveryCodes(
    String token,
    String serverUrl,
  ) async {
    try {
      final baseUrl = _baseUrlOf(serverUrl);
      final response = await _dio.post(
        '$baseUrl/api/v1/auth/2fa/recovery/acknowledge',
        data: const <String, dynamic>{},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (response.statusCode == 200) {
        return RecoveryAckResult.ok;
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        return RecoveryAckResult.authRejected;
      }
      return RecoveryAckResult.failed;
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      _debugLog('[AUTH_SERVICE] Recovery acknowledgement failed: $statusCode');
      if (statusCode == 401 || statusCode == 403) {
        return RecoveryAckResult.authRejected;
      }
      return RecoveryAckResult.failed;
    } catch (e) {
      _debugLog('[AUTH_SERVICE] Recovery acknowledgement unexpected error: $e');
      return RecoveryAckResult.failed;
    }
  }

  /// Verifies a TOTP or recovery code using the challenge from the first factor.
  ///
  /// [enroll] uses `/2fa/confirm` (first-time enrollment) instead of
  /// `/2fa/verify`. On success it returns a real session, never a fake token.
  Future<LoginResult> verifyTwoFactor({
    required String challengeToken,
    required String serverUrl,
    required String username,
    required String code,
    bool enroll = false,
  }) async {
    final baseUrl = _baseUrlOf(serverUrl);
    final path = enroll
        ? '/api/v1/auth/2fa/confirm'
        : '/api/v1/auth/2fa/verify';
    try {
      final response = await _dio.post(
        '$baseUrl$path',
        data: {'code': code.trim()},
        options: Options(
          headers: {'Authorization': 'Bearer $challengeToken'},
        ),
      );

      if (response.statusCode != 200) {
        _debugLog(
          '[AUTH_SERVICE] 2FA verification returned HTTP ${response.statusCode}',
        );
        final apiError = ApiError.fromResponse(
          response.statusCode,
          response.data,
          endpoint: '$baseUrl$path',
        );
        return LoginResult.error(
          apiError.fallbackMessage,
          apiError: apiError,
        );
      }

      if (response.data == null) {
        return LoginResult.error(
          'The server did not return an access token.',
          failureReason: LoginFailureReason.noToken,
        );
      }

      final result = _processLoginResponse(response.data, baseUrl, username);
      if (result.isSuccess) {
        final data = response.data;
        final codes = data is Map ? data['recovery_codes'] : null;
        if (codes is List) {
          return result.copyWithRecoveryCodes(
            codes.map((value) => value.toString()).toList(),
          );
        }
      }
      return result;
    } on DioException catch (e) {
      final apiError = ApiError.fromDio(
        e,
        endpoint: '$baseUrl$path',
      );
      _debugLog('[AUTH_SERVICE] 2FA verification failed: ${apiError.kind.name}');
      LoginFailureReason? reason;
      if (apiError.kind == ApiErrorKind.unauthenticated) {
        reason = _isExpiredChallengeDetail(apiError.detail)
            ? LoginFailureReason.twoFactorChallengeExpired
            : LoginFailureReason.twoFactorInvalidCode;
      }
      return LoginResult.error(
        apiError.fallbackMessage,
        apiError: apiError,
        failureReason: reason,
      );
    } catch (e) {
      _debugLog('[AUTH_SERVICE] 2FA verification unexpected error: $e');
      return LoginResult.error('Unexpected error: ${e.toString()}');
    }
  }

  /// LNbits returns 401 for both a wrong TOTP/recovery code and an expired or
  /// invalidated challenge. Distinguish them using the server detail so a
  /// mistyped code allows retry while an expired challenge returns to login.
  bool _isExpiredChallengeDetail(String? detail) {
    final lower = detail?.toLowerCase() ?? '';
    return lower.contains('expired') ||
        lower.contains('security changed') ||
        lower.contains('log in again') ||
        lower.contains('sign in again') ||
        lower.contains('invalid challenge') ||
        lower.contains('challenge');
  }

  LoginResult _processLoginResponse(dynamic data, String serverUrl, String username) {
    try {
      _debugLog('[AUTH_SERVICE] Processing login response');
      
      String? accessToken;
      String? userId;
      
      if (data is Map<String, dynamic>) {
        // Search for token in possible fields (JWT access_token first).
        accessToken = data['access_token'] ??
                     data['token'] ??
                     data['admin_key'] ??
                     data['adminkey'] ??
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

      // Never fabricate a session. Without a real token the app cannot
      // authenticate any request, so fail explicitly instead of entering with
      // a `session_<timestamp>` placeholder.
      return LoginResult.error(
        'The server did not return an access token.',
        failureReason: LoginFailureReason.noToken,
      );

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
      final baseUrl = _baseUrlOf(serverUrl);
      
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
          if (_isTwoFactorRequired(response.data)) {
            return _twoFactorResult(response, baseUrl, username);
          }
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
        // Search for token in possible fields (JWT access_token first).
        accessToken = data['access_token'] ??
                     data['token'] ??
                     data['admin_key'] ??
                     data['adminkey'] ??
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

      // Never fabricate a session (`new_user_<timestamp>`). Without a real
      // token the app cannot authenticate any request, so fail explicitly.
      return LoginResult.error(
        'The server did not return an access token.',
        failureReason: LoginFailureReason.noToken,
      );

    } catch (e) {
      return LoginResult.error('Error processing server response');
    }
  }

  /// Clears only the session keys.
  ///
  /// Never use `deleteAll()`: wallet keys and other local data must survive a
  /// token revocation so the user can log back in and keep their wallets.
  Future<void> logout() async {
    await Future.wait([
      _storage.delete(key: 'auth_token'),
      _storage.delete(key: 'user_id'),
      _storage.delete(key: 'server_url'),
      _storage.delete(key: 'username'),
      _storage.delete(key: 'login_time'),
      _storage.delete(key: 'session_expires'),
    ]);
  }

  Future<bool> isLoggedIn() async {
    try {
      final session = await getSession();
      return session != null;
    } catch (e) {
      return false;
    }
  }

  /// Validate session token with server.
  ///
  /// Distinguishes an explicit rejection (the server no longer accepts the
  /// token) from a transient failure (network/5xx), which must keep the local
  /// session instead of logging the user out.
  Future<SessionValidation> validateSession(
    String token,
    String serverUrl,
  ) async {
    final baseUrl = _baseUrlOf(serverUrl);
    try {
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

      // `acceptRedirectsAsSuccess` means a 3xx does not throw DioException, so
      // only an explicit 200 proves the session. A redirect, proxy notice or
      // any other status keeps the local session untouched.
      final statusCode = response.statusCode;
      if (statusCode != 200) {
        _debugLog(
          '[AUTH_SERVICE] Session check inconclusive ($statusCode); '
          'keeping local session',
        );
        return const SessionValidation.unreachable();
      }

      _debugLog('[AUTH_SERVICE] Session valid (200)');
      return const SessionValidation.valid();
    } on DioException catch (e) {
      if (e.type != DioExceptionType.badResponse) {
        _debugLog('[AUTH_SERVICE] Session check unreachable: ${e.type}');
        return const SessionValidation.unreachable();
      }

      final apiError = ApiError.fromDio(e, endpoint: '$baseUrl/api/v1/auth');
      final statusCode = e.response?.statusCode;

      // Only an explicit auth rejection ends the local session (`401` or `403`
      // with account-disabled detail, matching `ApiError.isAuthRejection`).
      // Everything else (generic 403 from a WAF/proxy, 404 maintenance page,
      // 400/405/408, 422, 429, 5xx, unknown) may be temporary and must keep
      // the session: the token can still be valid.
      switch (statusCode) {
        case 401:
          _debugLog('[AUTH_SERVICE] Session token revoked (401)');
          return SessionValidation.rejected(
            SessionEndReason.tokenRevoked,
            apiError,
          );
        case 403:
          if (apiError.kind == ApiErrorKind.accountDisabled) {
            _debugLog('[AUTH_SERVICE] Account disabled (403)');
            return SessionValidation.rejected(
              SessionEndReason.accountDisabled,
              apiError,
            );
          }
          _debugLog(
            '[AUTH_SERVICE] Session check inconclusive (generic 403); '
            'keeping session',
          );
          return const SessionValidation.unreachable();
        case 422:
          _debugLog(
            '[AUTH_SERVICE] Session check inconclusive (422); keeping session',
          );
          return const SessionValidation.unreachable();
        default:
          _debugLog(
            '[AUTH_SERVICE] Session check failed, keeping session '
            '($statusCode)',
          );
          return const SessionValidation.unreachable();
      }
    } catch (e) {
      _debugLog('[AUTH_SERVICE] Session validation unknown error: $e');
      return const SessionValidation.unreachable();
    }
  }
}

/// Typed non-HTTP authentication failure reasons for localized UI messages.
enum LoginFailureReason {
  noToken,
  twoFactorChallengeMissing,
  twoFactorChallengeExpired,
  twoFactorInvalidCode,
  twoFactorEnrollmentFailed,
}

/// Why a stored session was ended by the server.
enum SessionEndReason { tokenRevoked, accountDisabled, unknown }

/// Outcome of validating a stored session.
class SessionValidation {
  final bool isValid;
  final bool isRejected;
  final SessionEndReason? endReason;
  final ApiError? error;

  const SessionValidation.valid()
      : isValid = true,
        isRejected = false,
        endReason = null,
        error = null;

  /// Network or server failure: the token may still be good.
  const SessionValidation.unreachable()
      : isValid = false,
        isRejected = false,
        endReason = null,
        error = null;

  const SessionValidation.rejected(this.endReason, this.error)
      : isValid = false,
        isRejected = true;
}

class LoginResult {
  final bool isSuccess;
  final String? token;
  final String? userId;
  final String? serverUrl;
  final String? username;
  final String? error;
  final ApiError? apiError;
  final LoginFailureReason? failureReason;

  /// True when the first factor succeeded and a TOTP code is still required.
  final bool requiresTwoFactor;
  final bool enrollmentRequired;
  final String? challengeToken;
  final List<String>? recoveryCodes;

  LoginResult._({
    required this.isSuccess,
    this.token,
    this.userId,
    this.serverUrl,
    this.username,
    this.error,
    this.apiError,
    this.failureReason,
    this.requiresTwoFactor = false,
    this.enrollmentRequired = false,
    this.challengeToken,
    this.recoveryCodes,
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

  factory LoginResult.error(
    String error, {
    ApiError? apiError,
    LoginFailureReason? failureReason,
  }) {
    return LoginResult._(
      isSuccess: false,
      error: error,
      apiError: apiError,
      failureReason: failureReason,
    );
  }

  factory LoginResult.twoFactorRequired({
    required String challengeToken,
    required bool enrollmentRequired,
    required String serverUrl,
    required String username,
  }) {
    return LoginResult._(
      isSuccess: false,
      requiresTwoFactor: true,
      challengeToken: challengeToken,
      enrollmentRequired: enrollmentRequired,
      serverUrl: serverUrl,
      username: username,
    );
  }

  LoginResult copyWithRecoveryCodes(List<String> codes) {
    return LoginResult._(
      isSuccess: isSuccess,
      token: token,
      userId: userId,
      serverUrl: serverUrl,
      username: username,
      error: error,
      apiError: apiError,
      requiresTwoFactor: requiresTwoFactor,
      enrollmentRequired: enrollmentRequired,
      challengeToken: challengeToken,
      recoveryCodes: codes,
    );
  }
}

/// Secret and provisioning URI for first-time TOTP enrollment.
class TwoFactorSetup {
  final String secret;
  final String uri;

  const TwoFactorSetup({required this.secret, required this.uri});
}

/// Outcome of `POST /api/v1/auth/2fa/recovery/acknowledge`.
enum RecoveryAckResult { ok, authRejected, failed }

/// Outcome of `POST /api/v1/auth/2fa/setup`.
class TwoFactorSetupResult {
  final TwoFactorSetup? setup;
  final bool challengeExpired;

  const TwoFactorSetupResult.success(TwoFactorSetup this.setup)
      : challengeExpired = false;

  const TwoFactorSetupResult.expired()
      : setup = null,
        challengeExpired = true;

  const TwoFactorSetupResult.failed()
      : setup = null,
        challengeExpired = false;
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