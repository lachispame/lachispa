import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/saved_user.dart';

void _debugLog(String message) {
  if (kDebugMode) {
    print(message);
  }
}

/// Manages remembered login accounts and opt-in password persistence.
///
/// - Non-secret account metadata (`serverUrl`, `username`, `rememberPassword`,
///   timestamps) is stored in `SharedPreferences` under [savedAccountsKey].
/// - Opt-in passwords are stored **exclusively** in `FlutterSecureStorage`
///   (Android Keystore / `EncryptedSharedPreferences`, iOS Keychain) under a
///   key derived from `(serverUrl, username)`. Passwords are never written to
///   `SharedPreferences`, never base64-encoded with a custom scheme, and never
///   logged.
class UserCredentialsService {
  static const String legacyMasterKeyName = 'master_encryption_key';
  static const String legacySavedUsersKey = 'saved_users_list';
  static const String savedAccountsKey = 'saved_accounts_v2';
  static const String securePasswordKeyPrefix = 'saved_password_v2_';

  static const FlutterSecureStorage _defaultSecureStorage =
      FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  final FlutterSecureStorage _secureStorage;

  UserCredentialsService({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? _defaultSecureStorage;

  static final UserCredentialsService instance = UserCredentialsService();

  /// Stable `FlutterSecureStorage` key for a `(serverUrl, username)` pair.
  static String securePasswordKeyFor(String serverUrl, String username) {
    final digest = sha256
        .convert(utf8.encode('${serverUrl.trim()}\u0000${username.trim()}'))
        .toString();
    return '$securePasswordKeyPrefix$digest';
  }

  /// Migrates legacy `saved_users_list` entries at startup:
  /// - Extracts non-secret identities (`serverUrl`, `username`) into
  ///   `saved_accounts_v2`.
  /// - Migrates valid legacy passwords where `remember_password == 1` into
  ///   `FlutterSecureStorage` before deleting the legacy payload.
  /// - Permanently deletes `saved_users_list` and `master_encryption_key` from
  ///   both `SharedPreferences` and `FlutterSecureStorage`.
  ///
  /// Idempotent and safe on every startup. Never touches session tokens or
  /// wallet keys.
  Future<void> migrateLegacyCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasLegacyUsers = prefs.containsKey(legacySavedUsersKey);
      final hasLegacyMasterInPrefs = prefs.containsKey(legacyMasterKeyName);

      if (hasLegacyUsers) {
        final rawLegacy = prefs.getString(legacySavedUsersKey);
        List<SavedUser>? migratedAccounts;
        var savedV2 = true;

        if (rawLegacy != null && rawLegacy.isNotEmpty) {
          try {
            final decoded = jsonDecode(rawLegacy);
            if (decoded is List) {
              final existing = await _getSavedAccountsFromPrefs(prefs);
              final merged = <String, SavedUser>{
                for (final account in existing)
                  _accountKey(account.serverUrl, account.username): account,
              };

              var migratedCount = 0;
              for (final entry in decoded) {
                if (entry is Map<String, dynamic>) {
                  final parsed = SavedUser.tryFromMap(entry);
                  if (parsed == null) continue;

                  final key =
                      _accountKey(parsed.serverUrl, parsed.username);
                  final current = merged[key];
                  // Check recency BEFORE writing to FlutterSecureStorage so an
                  // older legacy entry can never overwrite a newer v2 password.
                  final winsMerge = current == null ||
                      _isMoreRecent(parsed.lastLogin, current.lastLogin);
                  if (!winsMerge) continue;

                  var remembered = false;
                  if (parsed.rememberPassword) {
                    final legacyPassword = _extractLegacyPassword(entry);
                    if (legacyPassword != null && legacyPassword.isNotEmpty) {
                      try {
                        await _secureStorage.write(
                          key: securePasswordKeyFor(
                            parsed.serverUrl,
                            parsed.username,
                          ),
                          value: legacyPassword,
                        );
                        remembered = true;
                      } catch (e) {
                        _debugLog(
                          '[UserCredentialsService] Could not migrate password to secure storage: ${e.runtimeType}',
                        );
                      }
                    }
                  }

                  merged[key] = parsed.copyWith(rememberPassword: remembered);
                  migratedCount++;
                }
              }

              if (merged.isNotEmpty) {
                migratedAccounts = merged.values.toList();
                savedV2 = await _saveAccountsToPrefs(prefs, migratedAccounts);
              }
              _debugLog(
                '[UserCredentialsService] Migrated $migratedCount legacy account identities',
              );
            }
          } catch (e) {
            // Log only the exception type: FormatException.toString() can
            // include a source excerpt containing legacy password_hash bytes.
            _debugLog(
              '[UserCredentialsService] Corrupt legacy user list discarded during migration: ${e.runtimeType}',
            );
          }
        }

        // Always remove legacy reversible passwords first. If the initial v2
        // write failed (e.g. near storage quota), retry once now that the
        // larger legacy payload has been freed.
        try {
          final removed = await prefs.remove(legacySavedUsersKey);
          if (!removed) {
            _debugLog(
              '[UserCredentialsService] SharedPreferences.remove($legacySavedUsersKey) returned false',
            );
          }
        } catch (e) {
          _debugLog(
            '[UserCredentialsService] Could not remove legacy user list: ${e.runtimeType}',
          );
        }
        if (!savedV2 && migratedAccounts != null) {
          await _saveAccountsToPrefs(prefs, migratedAccounts);
        }
      }

      if (hasLegacyMasterInPrefs) {
        try {
          final removed = await prefs.remove(legacyMasterKeyName);
          if (!removed) {
            _debugLog(
              '[UserCredentialsService] SharedPreferences.remove($legacyMasterKeyName) returned false',
            );
          }
        } catch (e) {
          _debugLog(
            '[UserCredentialsService] Could not remove legacy master key from prefs: ${e.runtimeType}',
          );
        }
      }

      // Always attempt to remove the legacy master key from secure storage.
      // This never touches session or wallet keys.
      try {
        await _secureStorage.delete(key: legacyMasterKeyName);
      } catch (e) {
        _debugLog(
          '[UserCredentialsService] Could not delete legacy master key from secure storage: ${e.runtimeType}',
        );
      }
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error during legacy migration: ${e.runtimeType}',
      );
    }
  }

  /// Decodes the legacy `base64(password||sha256(password+salt).substring(0,16))`
  /// format strictly in memory during one-time migration into secure storage.
  String? _extractLegacyPassword(Map<String, dynamic> entry) {
    final rawEncoded = entry['password_hash'];
    final rawSalt = entry['salt'];
    if (rawEncoded is! String || rawSalt is! String) return null;
    if (rawEncoded.isEmpty || rawSalt.isEmpty) return null;

    try {
      final decoded = utf8.decode(base64Decode(rawEncoded));
      final separatorIndex = decoded.lastIndexOf('||');
      if (separatorIndex <= 0) return null;

      final password = decoded.substring(0, separatorIndex);
      final storedHash = decoded.substring(separatorIndex + 2);
      final expectedHash = sha256
          .convert(utf8.encode(password + rawSalt))
          .toString()
          .substring(0, 16);

      if (storedHash != expectedHash) return null;
      return password;
    } catch (_) {
      return null;
    }
  }

  /// Saves opt-in credentials:
  /// - When [rememberPassword] is `true`, writes [password] exclusively to
  ///   `FlutterSecureStorage` and stores the non-secret identity in
  ///   `SharedPreferences`.
  /// - When [rememberPassword] is `false`, deletes any stored password from
  ///   `FlutterSecureStorage` and removes the account from remembered users.
  Future<bool> saveUserCredentials({
    required String serverUrl,
    required String username,
    required String password,
    required bool rememberPassword,
  }) async {
    final cleanServer = serverUrl.trim();
    final cleanUsername = username.trim();
    if (cleanServer.isEmpty || cleanUsername.isEmpty) {
      return false;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final secureKey = securePasswordKeyFor(cleanServer, cleanUsername);

      if (!rememberPassword) {
        try {
          await _secureStorage.delete(key: secureKey);
        } catch (e) {
          _debugLog(
            '[UserCredentialsService] Could not delete password from secure storage: ${e.runtimeType}',
          );
          // Keep metadata intact so a later retry/clear can still locate and
          // delete the secure-storage entry.
          return false;
        }
        return await _removeAccountFromPrefs(prefs, cleanServer, cleanUsername);
      }

      if (password.isEmpty) {
        return false;
      }

      final accounts = await _getSavedAccountsFromPrefs(prefs);
      final now = DateTime.now();
      final existingIndex = accounts.indexWhere(
        (u) => u.serverUrl == cleanServer && u.username == cleanUsername,
      );
      final isNewAccount = existingIndex < 0;

      // Write the secret exclusively to FlutterSecureStorage first.
      await _secureStorage.write(key: secureKey, value: password);

      if (existingIndex >= 0) {
        accounts[existingIndex] = accounts[existingIndex].copyWith(
          rememberPassword: true,
          lastLogin: now,
        );
      } else {
        accounts.add(
          SavedUser(
            serverUrl: cleanServer,
            username: cleanUsername,
            rememberPassword: true,
            lastLogin: now,
            createdAt: now,
          ),
        );
      }

      final metadataSaved = await _saveAccountsToPrefs(prefs, accounts);
      if (!metadataSaved && isNewAccount) {
        // Roll back the newly written secret so it is never left untracked.
        try {
          await _secureStorage.delete(key: secureKey);
        } catch (_) {}
      }
      return metadataSaved;
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error saving credentials: ${e.runtimeType}',
      );
      return false;
    }
  }

  /// Retrieves a saved opt-in password from `FlutterSecureStorage`.
  /// Returns `null` if the user has not opted in or no secret is stored.
  Future<String?> getSavedPassword(String serverUrl, String username) async {
    final cleanServer = serverUrl.trim();
    final cleanUsername = username.trim();
    if (cleanServer.isEmpty || cleanUsername.isEmpty) return null;

    try {
      final user = await getUserInfo(cleanServer, cleanUsername);
      if (user == null || !user.rememberPassword) {
        return null;
      }
      return await _secureStorage.read(
        key: securePasswordKeyFor(cleanServer, cleanUsername),
      );
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error reading saved password: ${e.runtimeType}',
      );
      return null;
    }
  }

  /// Returns remembered accounts for [serverUrl], most recently used first.
  Future<List<SavedUser>> getSavedUsers(String serverUrl) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accounts = await _getSavedAccountsFromPrefs(prefs);
      final filtered = accounts
          .where((user) => user.serverUrl == serverUrl && user.rememberPassword)
          .toList();
      filtered.sort((a, b) => _compareRecency(b, a));
      return filtered;
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error getting users: ${e.runtimeType}',
      );
      return [];
    }
  }

  /// Searches remembered accounts on [serverUrl] matching [usernamePattern].
  Future<List<SavedUser>> searchUsers(
    String serverUrl,
    String usernamePattern,
  ) async {
    try {
      final users = await getSavedUsers(serverUrl);
      if (usernamePattern.isEmpty) {
        return users;
      }
      final query = usernamePattern.toLowerCase();
      return users
          .where((user) => user.username.toLowerCase().contains(query))
          .toList();
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error searching users: ${e.runtimeType}',
      );
      return [];
    }
  }

  /// Returns username suggestions for [serverUrl] matching [partialUsername].
  Future<List<String>> getUserSuggestions(
    String serverUrl,
    String partialUsername,
  ) async {
    try {
      final users = partialUsername.isEmpty
          ? await getSavedUsers(serverUrl)
          : await searchUsers(serverUrl, partialUsername);
      return users.map((user) => user.username).toList();
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error getting suggestions: ${e.runtimeType}',
      );
      return [];
    }
  }

  /// Returns non-secret account metadata for `(serverUrl, username)`.
  Future<SavedUser?> getUserInfo(String serverUrl, String username) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accounts = await _getSavedAccountsFromPrefs(prefs);
      for (final user in accounts) {
        if (user.serverUrl == serverUrl && user.username == username) {
          return user;
        }
      }
      return null;
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error getting user info: ${e.runtimeType}',
      );
      return null;
    }
  }

  /// Removes a single account's metadata and its secure-storage password.
  /// Keeps metadata intact and returns `false` if secure deletion fails so
  /// the secret remains discoverable for retry.
  Future<bool> deleteUserCredentials(String serverUrl, String username) async {
    try {
      await _secureStorage.delete(
        key: securePasswordKeyFor(serverUrl, username),
      );
      final prefs = await SharedPreferences.getInstance();
      return await _removeAccountFromPrefs(prefs, serverUrl, username);
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error deleting account: ${e.runtimeType}',
      );
      return false;
    }
  }

  /// Clears all remembered accounts and their stored passwords without touching
  /// session tokens or wallet keys. Accounts whose secure deletion fails are
  /// retained in metadata so a future retry can still remove them.
  Future<void> clearAllCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accounts = await _getSavedAccountsFromPrefs(prefs);
      final failedDeletions = <SavedUser>[];
      for (final account in accounts) {
        try {
          await _secureStorage.delete(
            key: securePasswordKeyFor(account.serverUrl, account.username),
          );
        } catch (e) {
          _debugLog(
            '[UserCredentialsService] Failed to delete secure password during clear: ${e.runtimeType}',
          );
          failedDeletions.add(account);
        }
      }
      if (failedDeletions.isEmpty) {
        try {
          final removed = await prefs.remove(savedAccountsKey);
          if (!removed) {
            _debugLog(
              '[UserCredentialsService] SharedPreferences.remove($savedAccountsKey) returned false',
            );
          }
        } catch (e) {
          _debugLog(
            '[UserCredentialsService] Could not remove saved accounts: ${e.runtimeType}',
          );
        }
      } else {
        await _saveAccountsToPrefs(prefs, failedDeletions);
      }
      try {
        await prefs.remove(legacySavedUsersKey);
      } catch (_) {}
      try {
        await prefs.remove(legacyMasterKeyName);
      } catch (_) {}
      try {
        await _secureStorage.delete(key: legacyMasterKeyName);
      } catch (_) {}
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error clearing accounts: ${e.runtimeType}',
      );
    }
  }

  Future<List<SavedUser>> getAllUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await _getSavedAccountsFromPrefs(prefs);
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error getting all users: ${e.runtimeType}',
      );
      return [];
    }
  }

  String _accountKey(String serverUrl, String username) =>
      '$serverUrl\u0000$username';

  bool _isMoreRecent(DateTime? candidate, DateTime? current) {
    if (candidate == null) return false;
    if (current == null) return true;
    return candidate.isAfter(current);
  }

  int _compareRecency(SavedUser a, SavedUser b) {
    final aTime = a.lastLogin ?? a.createdAt;
    final bTime = b.lastLogin ?? b.createdAt;
    return aTime.compareTo(bTime);
  }

  Future<List<SavedUser>> _getSavedAccountsFromPrefs(
    SharedPreferences prefs,
  ) async {
    try {
      final raw = prefs.getString(savedAccountsKey);
      if (raw == null || raw.isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      final accounts = <SavedUser>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final parsed = SavedUser.tryFromMap(item);
          if (parsed != null) {
            accounts.add(parsed);
          }
        }
      }
      return accounts;
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error reading saved accounts: ${e.runtimeType}',
      );
      return [];
    }
  }

  Future<bool> _saveAccountsToPrefs(
    SharedPreferences prefs,
    List<SavedUser> accounts,
  ) async {
    try {
      final encoded = jsonEncode(accounts.map((u) => u.toMap()).toList());
      return await prefs.setString(savedAccountsKey, encoded);
    } catch (e) {
      _debugLog(
        '[UserCredentialsService] Error writing saved accounts: ${e.runtimeType}',
      );
      return false;
    }
  }

  Future<bool> _removeAccountFromPrefs(
    SharedPreferences prefs,
    String serverUrl,
    String username,
  ) async {
    final accounts = await _getSavedAccountsFromPrefs(prefs);
    accounts.removeWhere(
      (user) => user.serverUrl == serverUrl && user.username == username,
    );
    return await _saveAccountsToPrefs(prefs, accounts);
  }
}
