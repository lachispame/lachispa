import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/services/nfc_charge_service.dart';

class _FakeHceAdapter implements NfcHceAdapter {
  _FakeHceAdapter({
    this.supported = true,
    this.enabled = true,
    this.startResult = 'success',
  });

  bool supported;
  bool enabled;
  String? startResult;

  String? lastContent;
  bool? lastPersistMessage;
  int startCalls = 0;
  int stopCalls = 0;

  @override
  Future<bool> isNfcHceSupported() async => supported;

  @override
  Future<bool> isNfcEnabled() async => enabled;

  @override
  Future<String?> startNfcHce(
    String content, {
    String mimeType = 'text/plain',
    bool persistMessage = false,
  }) async {
    startCalls++;
    lastContent = content;
    lastPersistMessage = persistMessage;
    return startResult;
  }

  @override
  Future<void> stopNfcHce() async {
    stopCalls++;
  }
}

void main() {
  group('NfcChargeService.normalizeHcePayload', () {
    test('prepends lightning: to bare BOLT11 and LNURL payloads', () {
      expect(
        NfcChargeService.normalizeHcePayload('lnbc10u1p0test'),
        'lightning:lnbc10u1p0test',
      );
      expect(
        NfcChargeService.normalizeHcePayload('LNURL1DP68GURN8GHJ7'),
        'lightning:LNURL1DP68GURN8GHJ7',
      );
    });

    test('preserves lightning: prefix without duplicating it', () {
      expect(
        NfcChargeService.normalizeHcePayload('LIGHTNING:lnbc10u1p0test'),
        'lightning:lnbc10u1p0test',
      );
    });

    test('returns null for empty or whitespace payloads', () {
      expect(NfcChargeService.normalizeHcePayload(''), isNull);
      expect(NfcChargeService.normalizeHcePayload('   '), isNull);
      expect(NfcChargeService.normalizeHcePayload('lightning:   '), isNull);
    });
  });

  group('NfcChargeService HCE mode (#97)', () {
    test('reports hceNotSupported on non-Android platforms without calling plugin', () async {
      final adapter = _FakeHceAdapter(supported: true, enabled: true);
      final service = NfcChargeService(
        hceAdapter: adapter,
        isAndroidOverride: false,
      );
      final statuses = <NfcChargeStatus>[];

      expect(await service.isHceSupported(), isFalse);
      await service.startChargeSession(
        payload: 'lnbc10u1p0test',
        mode: NfcReceiveMode.hceWallet,
        onStatus: (r) => statuses.add(r.status),
      );

      expect(statuses, [NfcChargeStatus.hceNotSupported]);
      expect(adapter.startCalls, 0);
      service.dispose();
    });

    test('reports nfcDisabled when NFC is turned off', () async {
      final adapter = _FakeHceAdapter(supported: true, enabled: false);
      final service = NfcChargeService(
        hceAdapter: adapter,
        isAndroidOverride: true,
      );
      final statuses = <NfcChargeStatus>[];

      await service.startChargeSession(
        payload: 'lnbc10u1p0test',
        mode: NfcReceiveMode.hceWallet,
        onStatus: (r) => statuses.add(r.status),
      );

      expect(statuses, [NfcChargeStatus.nfcDisabled]);
      expect(adapter.startCalls, 0);
      service.dispose();
    });

    test('starts HCE with normalized lightning: URI and persistMessage=false', () async {
      final adapter = _FakeHceAdapter(
        supported: true,
        enabled: true,
        startResult: 'success',
      );
      final service = NfcChargeService(
        hceAdapter: adapter,
        isAndroidOverride: true,
      );
      final statuses = <NfcChargeStatus>[];

      await service.startChargeSession(
        payload: 'lnbc10u1p0test',
        mode: NfcReceiveMode.hceWallet,
        onStatus: (r) => statuses.add(r.status),
      );

      expect(statuses, [NfcChargeStatus.emulating]);
      expect(adapter.startCalls, 1);
      expect(adapter.lastContent, 'lightning:lnbc10u1p0test');
      expect(adapter.lastPersistMessage, isFalse);
      expect(service.isHceActive, isTrue);

      await service.stopSession();
      expect(service.isHceActive, isFalse);
      expect(service.isSessionActive, isFalse);
      expect(adapter.stopCalls, greaterThanOrEqualTo(2));
      service.dispose();
    });

    test('reports hceError when plugin fails to start emulation', () async {
      final adapter = _FakeHceAdapter(
        supported: true,
        enabled: true,
        startResult: 'failure',
      );
      final service = NfcChargeService(
        hceAdapter: adapter,
        isAndroidOverride: true,
      );
      final statuses = <NfcChargeStatus>[];

      await service.startChargeSession(
        payload: 'lnbc10u1p0test',
        mode: NfcReceiveMode.hceWallet,
        onStatus: (r) => statuses.add(r.status),
      );

      expect(statuses, [NfcChargeStatus.hceError]);
      expect(service.isHceActive, isFalse);
      expect(service.isSessionActive, isFalse);
      service.dispose();
    });
  });
}
