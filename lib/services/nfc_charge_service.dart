import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_nfc_hce/flutter_nfc_hce.dart';
import 'package:nfc_manager/nfc_manager.dart';
import '../core/utils/proxy_config.dart';
import 'app_info_service.dart';

void _debugLog(String message) {
  if (kDebugMode) {
    print('[NFC_CHARGE] $message');
  }
}

enum NfcReceiveMode {
  /// Emulates an NFC Type 4 NDEF tag via Android HCE so another Lightning
  /// wallet (e.g. Phoenix, Zeus, Breez) can tap and pay.
  hceWallet,

  /// Reads a physical BoltCard (LNURLw) and submits the generated BOLT11
  /// invoice to its withdraw callback.
  boltCardReader,
}

enum NfcChargeStatus {
  scanning,
  emulating,
  reading,
  charging,
  success,
  invalidTag,
  networkError,
  callbackError,
  hceNotSupported,
  nfcDisabled,
  hceError,
}

enum NfcTagErrorCode {
  incompatibleTag,
  invalidResponse,
  notBoltCard,
  incompleteData,
}

class NfcChargeResult {
  final NfcChargeStatus status;
  final String? message;
  final NfcTagErrorCode? tagError;

  const NfcChargeResult(this.status, {this.message, this.tagError});
}

/// Thin wrapper around `FlutterNfcHce` so unit tests can exercise HCE flows
/// without native platform channels.
abstract class NfcHceAdapter {
  Future<bool> isNfcHceSupported();
  Future<bool> isNfcEnabled();
  Future<String?> startNfcHce(
    String content, {
    String mimeType = 'text/plain',
    bool persistMessage = false,
  });
  Future<void> stopNfcHce();
}

class _FlutterNfcHceAdapter implements NfcHceAdapter {
  final FlutterNfcHce _plugin = FlutterNfcHce();

  @override
  Future<bool> isNfcHceSupported() async =>
      await _plugin.isNfcHceSupported() == true;

  @override
  Future<bool> isNfcEnabled() async => await _plugin.isNfcEnabled() == true;

  @override
  Future<String?> startNfcHce(
    String content, {
    String mimeType = 'text/plain',
    bool persistMessage = false,
  }) {
    return _plugin.startNfcHce(
      content,
      mimeType: mimeType,
      persistMessage: persistMessage,
    );
  }

  @override
  Future<void> stopNfcHce() async {
    await _plugin.stopNfcHce();
  }
}

class NfcChargeService {
  final Dio _dio = Dio();
  final NfcHceAdapter _hce;
  final bool _isAndroidOverride;
  bool _sessionActive = false;
  bool _processingTag = false;
  bool _hceActive = false;

  NfcChargeService({
    NfcHceAdapter? hceAdapter,
    bool? isAndroidOverride,
  })  : _hce = hceAdapter ?? _FlutterNfcHceAdapter(),
        _isAndroidOverride = isAndroidOverride ??
            (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    _configureDio();
  }

  void _configureDio() {
    _dio.options.headers['User-Agent'] = _isAndroidOverride
        ? AppInfoService.getUserAgent('Android')
        : AppInfoService.getUserAgent();
    _dio.options.headers['Accept'] = 'application/json';
    _dio.options.connectTimeout = const Duration(seconds: 15);
    _dio.options.receiveTimeout = const Duration(seconds: 15);
    _dio.options.sendTimeout = const Duration(seconds: 15);
    _dio.options.followRedirects = true;
    _dio.options.maxRedirects = 5;
    _dio.options.validateStatus =
        (status) => status != null && status >= 200 && status < 400;
    ProxyConfig.configureProxy(_dio);
  }

  /// Whether the current platform can support Android Host Card Emulation.
  bool get isHcePlatformSupported => _isAndroidOverride;

  /// Normalizes a BOLT11 invoice or LNURL into a `lightning:` URI for HCE
  /// emulation so external Lightning wallets recognize the NDEF payload.
  static String? normalizeHcePayload(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    if (lower.startsWith('lightning:')) {
      final rest = trimmed.substring(10).trim();
      return rest.isEmpty ? null : 'lightning:$rest';
    }
    if (lower.startsWith('lnbc') ||
        lower.startsWith('lntb') ||
        lower.startsWith('lnbcrt') ||
        lower.startsWith('lnurl')) {
      return 'lightning:$trimmed';
    }
    return trimmed;
  }

  static Future<bool> isAvailable() async {
    try {
      return await NfcManager.instance.isAvailable();
    } catch (e) {
      _debugLog('isAvailable threw: ${e.runtimeType}');
      return false;
    }
  }

  Future<bool> isHceSupported() async {
    if (!isHcePlatformSupported) return false;
    try {
      return await _hce.isNfcHceSupported();
    } catch (e) {
      _debugLog('isNfcHceSupported threw: ${e.runtimeType}');
      return false;
    }
  }

  Future<bool> isNfcEnabled() async {
    if (isHcePlatformSupported) {
      try {
        return await _hce.isNfcEnabled();
      } catch (e) {
        _debugLog('isNfcEnabled threw: ${e.runtimeType}');
      }
    }
    return isAvailable();
  }

  bool get isSessionActive => _sessionActive;
  bool get isHceActive => _hceActive;

  Future<void> startChargeSession({
    required String payload,
    required NfcReceiveMode mode,
    required void Function(NfcChargeResult) onStatus,
    String? alertMessage,
  }) async {
    if (_sessionActive) return;
    _sessionActive = true;

    try {
      switch (mode) {
        case NfcReceiveMode.hceWallet:
          await _startHceSession(payload: payload, onStatus: onStatus);
          break;
        case NfcReceiveMode.boltCardReader:
          await _startBoltCardReaderSession(
            invoice: payload,
            onStatus: onStatus,
            alertMessage: alertMessage,
          );
          break;
      }
    } catch (e) {
      _debugLog('startChargeSession error: ${e.runtimeType}');
      _sessionActive = false;
      _hceActive = false;
      onStatus(NfcChargeResult(
        mode == NfcReceiveMode.hceWallet
            ? NfcChargeStatus.hceError
            : NfcChargeStatus.networkError,
      ));
    }
  }

  Future<void> _startHceSession({
    required String payload,
    required void Function(NfcChargeResult) onStatus,
  }) async {
    if (!await isHceSupported()) {
      _sessionActive = false;
      onStatus(const NfcChargeResult(NfcChargeStatus.hceNotSupported));
      return;
    }
    if (!await isNfcEnabled()) {
      _sessionActive = false;
      onStatus(const NfcChargeResult(NfcChargeStatus.nfcDisabled));
      return;
    }

    final normalized = normalizeHcePayload(payload);
    if (normalized == null) {
      _sessionActive = false;
      onStatus(const NfcChargeResult(NfcChargeStatus.hceError));
      return;
    }

    final isInvoice = normalized.toLowerCase().startsWith('lightning:lnbc') ||
        normalized.toLowerCase().startsWith('lightning:lntb') ||
        normalized.toLowerCase().startsWith('lightning:lnbcrt');
    _debugLog(
      'Starting HCE emulation (${isInvoice ? 'INVOICE' : 'LNURL'}, length=${normalized.length})',
    );

    // Ensure reader mode and any previous HCE payload are stopped first.
    await _safeStopNfcManager();
    await _safeStopHce();
    await Future.delayed(const Duration(milliseconds: 300));

    // Abort if stopSession() was called during the cooldown window.
    if (!_sessionActive) return;

    final result = await _hce.startNfcHce(
      normalized,
      mimeType: 'text/plain',
      persistMessage: false,
    );

    final failed = result == null ||
        result.toLowerCase().contains('fail') ||
        result.toLowerCase().contains('error');
    if (failed) {
      _debugLog('startNfcHce reported failure');
      _sessionActive = false;
      _hceActive = false;
      onStatus(const NfcChargeResult(NfcChargeStatus.hceError));
      return;
    }

    _hceActive = true;
    onStatus(const NfcChargeResult(NfcChargeStatus.emulating));
  }

  Future<void> _startBoltCardReaderSession({
    required String invoice,
    required void Function(NfcChargeResult) onStatus,
    String? alertMessage,
  }) async {
    // Stop any active HCE emulation before starting NFC reader mode so the OS
    // does not intercept the physical card tap.
    if (isHcePlatformSupported) {
      await _safeStopHce();
      await Future.delayed(const Duration(milliseconds: 300));
    }

    if (!_sessionActive) return;

    onStatus(const NfcChargeResult(NfcChargeStatus.scanning));

    await NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443},
      invalidateAfterFirstRead: false,
      alertMessage: alertMessage,
      onDiscovered: (NfcTag tag) async {
        if (_processingTag) return;
        _processingTag = true;
        try {
          onStatus(const NfcChargeResult(NfcChargeStatus.reading));

          final url = _extractUriFromTag(tag);
          if (url == null) {
            onStatus(const NfcChargeResult(
              NfcChargeStatus.invalidTag,
              tagError: NfcTagErrorCode.incompatibleTag,
            ));
            await _safeStopNfcManager();
            return;
          }

          final metaResponse = await _dio.get(url);
          final meta = metaResponse.data;
          if (meta is! Map) {
            onStatus(const NfcChargeResult(
              NfcChargeStatus.invalidTag,
              tagError: NfcTagErrorCode.invalidResponse,
            ));
            await _safeStopNfcManager();
            return;
          }
          if (meta['tag'] != 'withdrawRequest') {
            onStatus(const NfcChargeResult(
              NfcChargeStatus.invalidTag,
              tagError: NfcTagErrorCode.notBoltCard,
            ));
            await _safeStopNfcManager();
            return;
          }

          final callbackValue = meta['callback'];
          final k1Value = meta['k1'];
          if (callbackValue is! String ||
              callbackValue.isEmpty ||
              k1Value is! String ||
              k1Value.isEmpty) {
            onStatus(const NfcChargeResult(
              NfcChargeStatus.invalidTag,
              tagError: NfcTagErrorCode.incompleteData,
            ));
            await _safeStopNfcManager();
            return;
          }

          onStatus(const NfcChargeResult(NfcChargeStatus.charging));

          final claim = await _dio.get(callbackValue, queryParameters: {
            'k1': k1Value,
            'pr': invoice,
          });

          final claimData = claim.data;
          if (claimData is Map && claimData['status'] == 'OK') {
            onStatus(const NfcChargeResult(NfcChargeStatus.success));
            await _safeStopNfcManager(alertMessage: 'OK');
          } else {
            final reason = claimData is Map
                ? claimData['reason']?.toString()
                : null;
            onStatus(NfcChargeResult(
              NfcChargeStatus.callbackError,
              message: reason,
            ));
            await _safeStopNfcManager(errorMessage: reason);
          }
        } catch (e) {
          _debugLog('Discovery handler error: ${e.runtimeType}');
          onStatus(const NfcChargeResult(NfcChargeStatus.networkError));
          await _safeStopNfcManager();
        } finally {
          _processingTag = false;
          _sessionActive = false;
        }
      },
    );
  }

  Future<void> stopSession() async {
    _sessionActive = false;
    _processingTag = false;
    await _safeStopNfcManager();
    await _safeStopHce();
  }

  Future<void> _safeStopNfcManager({
    String? alertMessage,
    String? errorMessage,
  }) async {
    try {
      await NfcManager.instance.stopSession(
        alertMessage: alertMessage,
        errorMessage: errorMessage,
      );
    } catch (_) {}
  }

  Future<void> _safeStopHce() async {
    if (!isHcePlatformSupported) return;
    try {
      await _hce.stopNfcHce();
    } catch (_) {}
    _hceActive = false;
  }

  String? _extractUriFromTag(NfcTag tag) {
    final ndef = Ndef.from(tag);
    if (ndef == null) {
      _debugLog('Tag does not support NDEF');
      return null;
    }
    final message = ndef.cachedMessage;
    if (message == null || message.records.isEmpty) {
      _debugLog('No NDEF records on tag');
      return null;
    }

    _debugLog('NDEF records found: ${message.records.length}');

    for (final record in message.records) {
      String? raw;

      if (record.typeNameFormat == NdefTypeNameFormat.nfcWellknown &&
          record.type.length == 1 &&
          record.type[0] == 0x55 &&
          record.payload.isNotEmpty) {
        final prefixIndex = record.payload[0];
        final prefix = (prefixIndex < NdefRecord.URI_PREFIX_LIST.length)
            ? NdefRecord.URI_PREFIX_LIST[prefixIndex]
            : '';
        final urlBytes = record.payload.sublist(1);
        raw = prefix + utf8.decode(urlBytes, allowMalformed: true);
      } else {
        final payload = record.payload;
        if (payload.isNotEmpty) {
          if (payload.length > 1) {
            final statusByte = payload[0];
            final encoding = ((statusByte & 0x80) == 0
                    ? utf8
                    : Encoding.getByName('utf-16')) ??
                utf8;
            final langLength = statusByte & 0x3F;
            if (payload.length > 1 + langLength) {
              final contentBytes = payload.sublist(1 + langLength);
              raw = encoding.decode(contentBytes);
            }
          } else {
            raw = utf8.decode(payload, allowMalformed: true).trim();
          }
        }
      }

      if (raw != null) {
        final normalized = _normalizeLnurlw(raw);
        if (normalized != null) {
          _debugLog('Valid LNURLw URI extracted (length=${normalized.length})');
          return normalized;
        }
      }
    }
    _debugLog('No valid LNURLw URI found on tag');
    return null;
  }

  String? _normalizeLnurlw(String raw) {
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    if (lower.startsWith('lnurlw://')) {
      return 'https://${raw.substring(9)}';
    }
    if (lower.startsWith('lnurlw:') && !lower.startsWith('lnurlw://')) {
      return 'https://${raw.substring(7)}';
    }
    if (lower.startsWith('https://') || lower.startsWith('http://')) {
      return raw;
    }
    return null;
  }

  void dispose() {
    _sessionActive = false;
    _processingTag = false;
    unawaited(_safeStopHce());
    _dio.close(force: true);
  }
}
