import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';

import '../services/server_version_service.dart';

enum ServerHealth { checking, healthy, unhealthy }

class ServerProvider with ChangeNotifier {
  String _selectedServer = 'https://lachispa.me';
  String _customServerUrl = '';
  bool _isLoading = false;
  String? _errorMessage;
  ServerHealth _serverHealth = ServerHealth.checking;
  int _healthRequestId = 0;

  final ServerVersionService _versionService;
  String? _serverVersion;
  DateTime? _serverVersionCheckedAt;
  Future<void>? _versionRequest;
  (String, String)? _versionRequestKey;

  static const String _versionKeyPrefix = 'server_version_';
  static const String _versionCheckedAtKeyPrefix =
      'server_version_checked_at_';

  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 3),
    receiveTimeout: const Duration(seconds: 3),
    validateStatus: (_) => true,
  ));

  ServerProvider({ServerVersionService? versionService})
      : _versionService = versionService ?? ServerVersionService();

  static const Map<String, String> _defaultServers = {
    'LaChispa': 'https://lachispa.me',
  };

  String _normalizeServerUrl(String url) {
    var normalized = url.trim();
    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      normalized = 'https://$normalized';
    }
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  String get selectedServer => _selectedServer;
  String get customServerUrl => _customServerUrl;
  String get currentServerUrl => _selectedServer;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Map<String, String> get defaultServers => _defaultServers;
  ServerHealth get serverHealth => _serverHealth;

  /// LNbits version reported by the selected server, when known.
  ///
  /// Diagnostic only: `null` means it was never fetched or the lookup failed.
  String? get serverVersion => _serverVersion;

  /// When [serverVersion] was last confirmed by the server.
  DateTime? get serverVersionCheckedAt => _serverVersionCheckedAt;

  String _versionKey(String serverUrl) => '$_versionKeyPrefix$serverUrl';

  String _versionCheckedAtKey(String serverUrl) =>
      '$_versionCheckedAtKeyPrefix$serverUrl';

  /// Loads the cached version for the selected server.
  ///
  /// The cache makes the version available in Settings and in the session-end
  /// notice even before, or without, a successful `GET /api/v1/status`.
  Future<void> _loadCachedVersion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _serverVersion = ServerVersionService.sanitizeVersion(
        prefs.getString(_versionKey(_selectedServer)),
      );
      final checkedAt =
          prefs.getInt(_versionCheckedAtKey(_selectedServer));
      _serverVersionCheckedAt = checkedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(checkedAt, isUtc: true);
    } catch (_) {
      _serverVersion = null;
      _serverVersionCheckedAt = null;
    }
  }

  /// Fetches the server version once per session, silently.
  ///
  /// [serverUrl] must come from the authenticated session so [authToken] is
  /// never sent to an unrelated or not-yet-restored default server.
  ///
  /// Must never block or fail the caller: the version is auxiliary
  /// diagnostics. A failed lookup keeps the cached value, if any.
  Future<void> refreshServerVersion({
    required String serverUrl,
    required String authToken,
  }) async {
    if (serverUrl.trim().isEmpty || authToken.isEmpty) return;

    final targetServer = _normalizeServerUrl(serverUrl);
    final requestKey = (targetServer, authToken);
    final inFlight = _versionRequest;
    if (inFlight != null && _versionRequestKey == requestKey) {
      return inFlight;
    }

    final request = _fetchAndCacheVersion(targetServer, authToken);
    _versionRequest = request;
    _versionRequestKey = requestKey;
    try {
      await request;
    } finally {
      if (identical(_versionRequest, request)) {
        _versionRequest = null;
        _versionRequestKey = null;
      }
    }
  }

  Future<void> _fetchAndCacheVersion(
    String serverUrl,
    String authToken,
  ) async {
    final version = await _versionService.fetchVersion(
      serverUrl: serverUrl,
      authToken: authToken,
    );
    if (version == null) return;

    final checkedAt = DateTime.now().toUtc();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_versionKey(serverUrl), version);
      await prefs.setInt(
        _versionCheckedAtKey(serverUrl),
        checkedAt.millisecondsSinceEpoch,
      );
    } catch (_) {
      // Persisting is best effort; the in-memory value still works.
    }

    // The user may have switched servers while the request was in flight.
    if (serverUrl != _normalizeServerUrl(_selectedServer)) return;
    _serverVersion = version;
    _serverVersionCheckedAt = checkedAt;
    notifyListeners();
  }

  Future<void> checkHealth() async {
    final requestId = ++_healthRequestId;
    _serverHealth = ServerHealth.checking;
    notifyListeners();
    try {
      final resp = await _dio.get('$_selectedServer/api/v1/health');
      if (requestId != _healthRequestId) return;
      _serverHealth = (resp.statusCode == 200)
          ? ServerHealth.healthy
          : ServerHealth.unhealthy;
    } catch (_) {
      if (requestId != _healthRequestId) return;
      _serverHealth = ServerHealth.unhealthy;
    }
    notifyListeners();
  }

  String get serverDisplayName {
    return _getServerDisplayName(_selectedServer);
  }
  
  String getServerDisplayName(String serverUrl) {
    return _getServerDisplayName(serverUrl);
  }
  
  String _getServerDisplayName(String serverUrl) {
    for (String name in _defaultServers.keys) {
      if (_defaultServers[name] == serverUrl) {
        return name;
      }
    }
    return serverUrl;
  }

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final storedServer =
          prefs.getString('selected_server') ?? 'https://lachispa.me';
      final storedCustom = prefs.getString('custom_server_url') ?? '';
      _selectedServer = _normalizeServerUrl(storedServer);
      _customServerUrl =
          storedCustom.isEmpty ? '' : _normalizeServerUrl(storedCustom);
      await _loadCachedVersion();

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error loading server configuration';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectServer(String serverUrl) async {
    if (serverUrl == _selectedServer) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final normalizedUrl = _normalizeServerUrl(serverUrl);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_server', normalizedUrl);

      if (!_defaultServers.containsValue(normalizedUrl)) {
        await prefs.setString('custom_server_url', normalizedUrl);
      }

      _selectedServer = normalizedUrl;
      await _loadCachedVersion();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error saving selected server';
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  void setCustomServerUrl(String url) {
    _customServerUrl = url;
    notifyListeners();
  }

  Future<void> applyCustomServer() async {
    if (_customServerUrl.isEmpty) {
      _errorMessage = 'Server URL cannot be empty';
      notifyListeners();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _customServerUrl = _normalizeServerUrl(_customServerUrl);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_server', _customServerUrl);
      await prefs.setString('custom_server_url', _customServerUrl);

      _selectedServer = _customServerUrl;
      await _loadCachedVersion();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error configuring custom server';
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> resetToDefault() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('selected_server');
      await prefs.remove('custom_server_url');
      
      _selectedServer = 'https://lachispa.me';
      _customServerUrl = '';
      await _loadCachedVersion();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error resetting configuration';
      _isLoading = false;
      notifyListeners();
    }
  }
}