import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/providers/server_provider.dart';
import 'package:lachispa/services/server_version_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVersionService extends ServerVersionService {
  _FakeVersionService() : super(dio: Dio());

  final List<String> calls = <String>[];
  String? result;
  Completer<void>? gate;

  @override
  Future<String?> fetchVersion({
    required String serverUrl,
    required String authToken,
  }) async {
    calls.add(serverUrl);
    if (gate != null) await gate!.future;
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeVersionService versionService;
  late ServerProvider provider;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    versionService = _FakeVersionService();
    provider = ServerProvider(versionService: versionService);
  });

  test('loads the cached version on initialize', () async {
    SharedPreferences.setMockInitialValues({
      'selected_server': 'https://lachispa.me',
      'server_version_https://lachispa.me': '1.7.1',
      'server_version_checked_at_https://lachispa.me': 1763000000000,
    });

    await provider.initialize();

    expect(provider.serverVersion, '1.7.1');
    expect(
      provider.serverVersionCheckedAt,
      DateTime.fromMillisecondsSinceEpoch(1763000000000, isUtc: true),
    );
  });

  test('refresh stores, caches and notifies', () async {
    await provider.initialize();
    versionService.result = '1.7.1';
    var notifications = 0;
    provider.addListener(() => notifications++);

    await provider.refreshServerVersion(authToken: 'token');

    expect(provider.serverVersion, '1.7.1');
    expect(provider.serverVersionCheckedAt, isNotNull);
    expect(notifications, 1);
    expect(versionService.calls, ['https://lachispa.me']);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('server_version_https://lachispa.me'), '1.7.1');
    expect(
      prefs.getInt('server_version_checked_at_https://lachispa.me'),
      provider.serverVersionCheckedAt!.millisecondsSinceEpoch,
    );
  });

  test('a failed lookup keeps the cached version', () async {
    SharedPreferences.setMockInitialValues({
      'server_version_https://lachispa.me': '1.6.2',
      'server_version_checked_at_https://lachispa.me': 1763000000000,
    });
    await provider.initialize();
    versionService.result = null;

    await provider.refreshServerVersion(authToken: 'token');

    expect(provider.serverVersion, '1.6.2');
    expect(
      provider.serverVersionCheckedAt,
      DateTime.fromMillisecondsSinceEpoch(1763000000000, isUtc: true),
    );
  });

  test('switching servers loads that server cache', () async {
    SharedPreferences.setMockInitialValues({
      'server_version_https://other.example': '1.6.2',
    });
    await provider.initialize();
    expect(provider.serverVersion, isNull);

    await provider.selectServer('https://other.example');
    expect(provider.serverVersion, '1.6.2');

    await provider.selectServer('https://third.example');
    expect(provider.serverVersion, isNull);
  });

  test('concurrent lookups share a single request', () async {
    await provider.initialize();
    versionService.result = '1.7.1';
    versionService.gate = Completer<void>();

    final first = provider.refreshServerVersion(authToken: 'token');
    final second = provider.refreshServerVersion(authToken: 'token');

    expect(versionService.calls, hasLength(1));

    versionService.gate!.complete();
    await Future.wait([first, second]);

    expect(provider.serverVersion, '1.7.1');
    expect(versionService.calls, hasLength(1));
  });
}
