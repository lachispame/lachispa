import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/services/user_credentials_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemorySecureStorage extends FlutterSecureStorage {
  _InMemorySecureStorage([Map<String, String>? initial])
      : data = Map<String, String>.from(initial ?? {});

  final Map<String, String> data;

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    data.remove(key);
  }
}

String _legacyEncode(String password, String salt) {
  final verificationHash =
      sha256.convert(utf8.encode(password + salt)).toString().substring(0, 16);
  return base64Encode(utf8.encode('$password||$verificationHash'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserCredentialsService migration & opt-in secure storage (#129)', () {
    test(
      'migrates valid opt-in passwords to FlutterSecureStorage, removes legacy keys, and keeps session & wallet keys',
      () async {
        final legacyPayload = jsonEncode([
          {
            'id': 1,
            'server_url': 'https://lachispa.me',
            'username': 'alice',
            'password_hash': _legacyEncode('super-secret', 'random-salt-1'),
            'salt': 'random-salt-1',
            'remember_password': 1,
            'last_login': '2026-12-01T10:00:00.000Z',
            'created_at': '2026-11-01T10:00:00.000Z',
          },
          {
            'id': 2,
            'server_url': 'https://other.node',
            'username': 'bob',
            'password_hash': _legacyEncode('not-remembered', 'random-salt-2'),
            'salt': 'random-salt-2',
            'remember_password': 0,
            'last_login': null,
            'created_at': '2026-11-02T10:00:00.000Z',
          },
        ]);

        SharedPreferences.setMockInitialValues({
          UserCredentialsService.legacySavedUsersKey: legacyPayload,
          UserCredentialsService.legacyMasterKeyName: 'legacy-master-key-prefs',
        });

        final secureStorage = _InMemorySecureStorage({
          UserCredentialsService.legacyMasterKeyName: 'legacy-master-key-secure',
          'auth_token': 'real-jwt-token',
          'wallet_admin_key': 'wallet-admin-secret',
        });

        final service = UserCredentialsService(secureStorage: secureStorage);
        await service.migrateLegacyCredentials();

        final prefs = await SharedPreferences.getInstance();

        // Legacy keys are completely removed from both stores.
        expect(prefs.containsKey(UserCredentialsService.legacySavedUsersKey), isFalse);
        expect(prefs.containsKey(UserCredentialsService.legacyMasterKeyName), isFalse);
        expect(
          secureStorage.data.containsKey(UserCredentialsService.legacyMasterKeyName),
          isFalse,
        );

        // Session token and wallet keys are untouched.
        expect(secureStorage.data['auth_token'], 'real-jwt-token');
        expect(secureStorage.data['wallet_admin_key'], 'wallet-admin-secret');

        // SharedPreferences v2 store has zero passwords, hashes or salts.
        final rawV2 = prefs.getString(UserCredentialsService.savedAccountsKey);
        expect(rawV2, isNotNull);
        expect(rawV2, isNot(contains('super-secret')));
        expect(rawV2, isNot(contains('not-remembered')));
        expect(rawV2, isNot(contains('password_hash')));
        expect(rawV2, isNot(contains('salt')));

        // Alice's opted-in password migrated into FlutterSecureStorage.
        expect(
          await service.getSavedPassword('https://lachispa.me', 'alice'),
          'super-secret',
        );
        expect(
          (await service.getSavedUsers('https://lachispa.me')).map((u) => u.username),
          ['alice'],
        );

        // Bob had remember_password=0 so no password was migrated.
        expect(
          await service.getSavedPassword('https://other.node', 'bob'),
          isNull,
        );
        expect(await service.getSavedUsers('https://other.node'), isEmpty);
      },
    );

    test('is idempotent and preserves migrated credentials across startups', () async {
      SharedPreferences.setMockInitialValues({
        UserCredentialsService.legacySavedUsersKey: jsonEncode([
          {
            'server_url': 'https://lachispa.me',
            'username': 'alice',
            'password_hash': _legacyEncode('s3cr3t', 's1'),
            'salt': 's1',
            'remember_password': 1,
            'created_at': '2026-11-01T10:00:00.000Z',
          },
        ]),
      });

      final secureStorage = _InMemorySecureStorage();
      final service = UserCredentialsService(secureStorage: secureStorage);

      await service.migrateLegacyCredentials();
      await service.migrateLegacyCredentials();

      final users = await service.getSavedUsers('https://lachispa.me');
      expect(users, hasLength(1));
      expect(users.single.username, 'alice');
      expect(
        await service.getSavedPassword('https://lachispa.me', 'alice'),
        's3cr3t',
      );
    });

    test('deletes corrupt legacy payload and master key safely', () async {
      SharedPreferences.setMockInitialValues({
        UserCredentialsService.legacySavedUsersKey: '{not valid json',
        UserCredentialsService.legacyMasterKeyName: 'legacy-master',
      });
      final secureStorage = _InMemorySecureStorage({
        UserCredentialsService.legacyMasterKeyName: 'legacy-master',
      });

      final service = UserCredentialsService(secureStorage: secureStorage);
      await service.migrateLegacyCredentials();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(UserCredentialsService.legacySavedUsersKey), isFalse);
      expect(prefs.containsKey(UserCredentialsService.legacyMasterKeyName), isFalse);
      expect(
        secureStorage.data.containsKey(UserCredentialsService.legacyMasterKeyName),
        isFalse,
      );
      expect(await service.getAllUsers(), isEmpty);
    });

    test(
      'saveUserCredentials stores opt-in password exclusively in FlutterSecureStorage and deletes on opt-out',
      () async {
        SharedPreferences.setMockInitialValues({});
        final secureStorage = _InMemorySecureStorage({
          'auth_token': 'keep-jwt',
        });
        final service = UserCredentialsService(secureStorage: secureStorage);

        // Opt-in save
        expect(
          await service.saveUserCredentials(
            serverUrl: 'https://lachispa.me',
            username: 'alice',
            password: 'my-password-123',
            rememberPassword: true,
          ),
          isTrue,
        );

        final prefs = await SharedPreferences.getInstance();
        final rawV2 = prefs.getString(UserCredentialsService.savedAccountsKey)!;
        expect(rawV2, isNot(contains('my-password-123')));
        expect(
          secureStorage.data[UserCredentialsService.securePasswordKeyFor(
            'https://lachispa.me',
            'alice',
          )],
          'my-password-123',
        );
        expect(
          await service.getSavedPassword('https://lachispa.me', 'alice'),
          'my-password-123',
        );

        // Opt-out removes both secure-storage secret and metadata without touching JWT
        expect(
          await service.saveUserCredentials(
            serverUrl: 'https://lachispa.me',
            username: 'alice',
            password: 'my-password-123',
            rememberPassword: false,
          ),
          isTrue,
        );
        expect(
          await service.getSavedPassword('https://lachispa.me', 'alice'),
          isNull,
        );
        expect(
          secureStorage.data.containsKey(
            UserCredentialsService.securePasswordKeyFor(
              'https://lachispa.me',
              'alice',
            ),
          ),
          isFalse,
        );
        expect(await service.getSavedUsers('https://lachispa.me'), isEmpty);
        expect(secureStorage.data['auth_token'], 'keep-jwt');
      },
    );
  });
}
