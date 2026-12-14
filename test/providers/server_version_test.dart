import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/providers/server_provider.dart';
import 'package:lachispa/services/server_version_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeVersionService extends ServerVersionService {
  _FakeVersionService() : super(dio: Dio());

  final List<String> calls = <String>[];
  final Map<String, String?> resultsByServer = <String, String?>{};
  final Map<String, Completer<void>> gatesByServer = <String, Completer<void>>{};
  String? result;
  Completer<void>? gate;

  @override
  Future<String?> fetchVersion({
    required String serverUrl,
    required String authToken,
  }) async {
    calls.add(serverUrl);
    final serverGate = gatesByServer[serverUrl] ?? gate;
    if (serverGate != null) await serverGate.future;
    if (resultsByServer.containsKey(serverUrl)) {
      return resultsByServer[serverUrl];
    }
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

    await provider.refreshServerVersion(
      serverUrl: 'https://lachispa.me',
      authToken: 'token',
    );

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

    await provider.refreshServerVersion(
      serverUrl: 'https://lachispa.me',
      authToken: 'token',
    );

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

    final first = provider.refreshServerVersion(
      serverUrl: 'https://lachispa.me',
      authToken: 'token',
    );
    final second = provider.refreshServerVersion(
      serverUrl: 'https://lachispa.me',
      authToken: 'token',
    );

    expect(versionService.calls, hasLength(1));

    versionService.gate!.complete();
    await Future.wait([first, second]);

    expect(provider.serverVersion, '1.7.1');
    expect(versionService.calls, hasLength(1));
  });

  test('sends the session token only to the session server before initialize',
      () async {
    versionService.result = '1.7.1';

    // ServerProvider has not called initialize(), so selectedServer is still
    // the default https://lachispa.me. The lookup must target the session
    // server instead of leaking the token to the default server.
    await provider.refreshServerVersion(
      serverUrl: 'https://custom.lnbits.example/',
      authToken: 'custom-jwt',
    );

    expect(versionService.calls, ['https://custom.lnbits.example']);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('server_version_https://custom.lnbits.example'),
      '1.7.1',
    );
    expect(provider.serverVersion, isNull);
  });

  test('does not share an in-flight request across different servers/sessions',
      () async {
    await provider.initialize();
    final gateA = Completer<void>();
    final gateB = Completer<void>();
    versionService.gatesByServer['https://lachispa.me'] = gateA;
    versionService.gatesByServer['https://other.example'] = gateB;
    versionService.resultsByServer['https://lachispa.me'] = '1.6.2';
    versionService.resultsByServer['https://other.example'] = '1.7.1';

    final requestA = provider.refreshServerVersion(
      serverUrl: 'https://lachispa.me',
      authToken: 'token-a',
    );

    await provider.selectServer('https://other.example');
    final requestB = provider.refreshServerVersion(
      serverUrl: 'https://other.example',
      authToken: 'token-b',
    );

    expect(
      versionService.calls,
      ['https://lachispa.me', 'https://other.example'],
    );

    gateB.complete();
    await requestB;
    expect(provider.serverVersion, '1.7.1');

    // Late completion of server A must not overwrite server B in memory.
    gateA.complete();
    await requestA;
    expect(provider.serverVersion, '1.7.1');
  });
}
