/// Non-secret account identity remembered for login suggestions.
///
/// Passwords are never stored in this model or in `SharedPreferences`. When
/// [rememberPassword] is `true`, the password is stored exclusively in
/// `FlutterSecureStorage` by `UserCredentialsService`.
class SavedUser {
  final String serverUrl;
  final String username;
  final bool rememberPassword;
  final DateTime? lastLogin;
  final DateTime createdAt;

  SavedUser({
    required this.serverUrl,
    required this.username,
    this.rememberPassword = false,
    this.lastLogin,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'server_url': serverUrl,
      'username': username,
      'remember_password': rememberPassword ? 1 : 0,
      'last_login': lastLogin?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Parses either a v2 record or a legacy record, ignoring any legacy
  /// `password_hash` or `salt` fields so secrets are never carried forward
  /// into `SharedPreferences`.
  static SavedUser? tryFromMap(Map<String, dynamic> map) {
    final rawServer = map['server_url'];
    final rawUsername = map['username'];
    if (rawServer is! String || rawUsername is! String) {
      return null;
    }
    final serverUrl = rawServer.trim();
    final username = rawUsername.trim();
    if (serverUrl.isEmpty || username.isEmpty) {
      return null;
    }

    final rawRemember = map['remember_password'];
    final remember = rawRemember == 1 || rawRemember == true;
    final rawLastLogin = map['last_login'];
    final rawCreatedAt = map['created_at'];

    return SavedUser(
      serverUrl: serverUrl,
      username: username,
      rememberPassword: remember,
      lastLogin:
          rawLastLogin is String ? DateTime.tryParse(rawLastLogin) : null,
      createdAt: (rawCreatedAt is String
              ? DateTime.tryParse(rawCreatedAt)
              : null) ??
          DateTime.now(),
    );
  }

  factory SavedUser.fromMap(Map<String, dynamic> map) {
    final parsed = tryFromMap(map);
    if (parsed == null) {
      throw const FormatException('Invalid SavedUser map');
    }
    return parsed;
  }

  SavedUser copyWith({
    String? serverUrl,
    String? username,
    bool? rememberPassword,
    DateTime? lastLogin,
    DateTime? createdAt,
  }) {
    return SavedUser(
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
      rememberPassword: rememberPassword ?? this.rememberPassword,
      lastLogin: lastLogin ?? this.lastLogin,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'SavedUser{serverUrl: $serverUrl, username: $username, rememberPassword: $rememberPassword, lastLogin: $lastLogin}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SavedUser &&
        other.serverUrl == serverUrl &&
        other.username == username;
  }

  @override
  int get hashCode => serverUrl.hashCode ^ username.hashCode;
}
