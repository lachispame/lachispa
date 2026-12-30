import 'package:dio/dio.dart';
import 'dart:math' as math;
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode, defaultTargetPlatform, TargetPlatform;
import '../models/lightning_invoice.dart';
import '../models/decoded_invoice.dart';
import '../core/api/api_client.dart';
import '../core/api/api_error.dart';
import '../core/api/redaction.dart';
import '../core/utils/proxy_config.dart';
import 'app_info_service.dart';
import 'payment_error.dart';

void _debugLog(String message) {
  if (kDebugMode) {
    print(message);
  }
}

/// Whether a failed endpoint should fall through to the next candidate.
///
/// LNbits deployments expose invoice and decode operations under several
/// paths, so a missing or renamed route may still exist on another path. Only
/// authentication, throttling and non-520 server failures are definitive.
bool _shouldTryNextEndpoint(int? statusCode) {
  if (statusCode == null) return true;
  if (statusCode == 401 || statusCode == 403 || statusCode == 429) return false;
  if (statusCode >= 500) return statusCode == 520;
  return true;
}

/// A 404/405 that only says the route is absent, as opposed to a definitive
/// answer from an endpoint that exists.
bool _isGenericRouteMiss(ApiError error) {
  if (error.kind == ApiErrorKind.walletKeyStale) return false;
  return error.statusCode == 404 || error.statusCode == 405;
}

/// Keeps the most specific failure when several fallback endpoints fail.
///
/// The canonical endpoint may reject the request (400/422) or report a stale
/// wallet key while a later fallback simply answers `404 Not Found`. That
/// generic route miss must not replace the actionable error.
ApiError? _preferApiError(ApiError? current, ApiError candidate) {
  if (current == null) return candidate;
  if (_isGenericRouteMiss(current) && !_isGenericRouteMiss(candidate)) {
    return candidate;
  }
  return current;
}

/// State of an outgoing payment as reported by LNbits.
class PaymentStatusSnapshot {
  const PaymentStatusSnapshot({required this.status, this.feeMsat});

  /// `success`, `pending` or `failed`.
  final String status;

  /// Fee in millisatoshis (negative for outgoing payments). While the payment
  /// is pending this is the fee reserve, not the final fee.
  final int? feeMsat;
}

class InvoiceService {
  static const _androidTimeout = Duration(seconds: 30);
  static const _defaultTimeout = Duration(seconds: 20);

  final ApiClient _client;
  Dio get _dio => _client.dio;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// [client] lets tests inject an [ApiClient] with a mocked adapter.
  InvoiceService({ApiClient? client})
      : _client = client ?? ApiClient(
          connectTimeout:
              (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                  ? _androidTimeout
                  : _defaultTimeout,
          androidRequestHeaders:
              !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
          userAgentPlatform: (() {
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
              return 'Android';
            }
            if (kIsWeb) return 'Web';
            return null;
          })(),
          acceptRedirectsAsSuccess: true,
        );

  void _configureProxyForDio(Dio dio, {bool enableLogging = false}) {
    ProxyConfig.configureProxy(dio, enableLogging: enableLogging);
  }

  /// Creates a new Lightning invoice
  /// 
  /// [serverUrl] - LNBits server URL
  /// [adminKey] - Wallet admin key
  /// [amount] - Amount in satoshis
  /// [memo] - Optional invoice description
  /// [originalFiatCurrency] - Original fiat currency (ZAR, USD, etc.)
  /// [originalFiatAmount] - Original fiat amount
  /// [originalFiatRate] - Original fiat rate (sats per unit)
  /// 
  /// Returns a [LightningInvoice] with the created invoice data
  Future<LightningInvoice> createInvoice({
    required String serverUrl,
    required String adminKey,
    required int amount,
    String? memo,
    String? comment,
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    try {
      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }

      _debugLog('[INVOICE_SERVICE] Creating invoice: $amount sats, memo: "$memo"');
      if (originalFiatCurrency != null && originalFiatAmount != null) {
        _debugLog('[INVOICE_SERVICE] Original fiat: $originalFiatAmount $originalFiatCurrency (rate: $originalFiatRate)');
      }

      // Embed fiat info in memo since LNBits does not preserve custom extra keys
      // This guarantees the memo fallback parser in TransactionInfo finds the data
      final String effectiveMemo;
      if (originalFiatCurrency != null && originalFiatAmount != null) {
        final fiatSuffix = '${originalFiatAmount.toStringAsFixed(2)} $originalFiatCurrency';
        final alreadyFiatMemo = memo != null &&
            RegExp('^\\d+(?:\\.\\d+)?\\s*${RegExp.escape(originalFiatCurrency)}\$')
                .hasMatch(memo.trim());
        if (alreadyFiatMemo) {
          effectiveMemo = memo.trim();
        } else if (memo != null && memo.trim().isNotEmpty) {
          effectiveMemo = '$memo | $fiatSuffix';
        } else {
          effectiveMemo = fiatSuffix;
        }
      } else {
        effectiveMemo = memo ?? '';
      }

      final headers = {
        'X-API-KEY': adminKey,
        'Content-Type': 'application/json',
      };

        
      // Build extras with fiat information if provided
      // Try multiple approaches to ensure LNBits accepts the fiat data
      Map<String, dynamic>? extras;
      if (originalFiatCurrency != null && originalFiatAmount != null && originalFiatRate != null) {
        extras = {
          // Original approach - put fiat info in extras
          'fiat_currency': originalFiatCurrency,
          'fiat_amount': originalFiatAmount,
          'fiat_rate': originalFiatRate,
          'btc_rate': (originalFiatAmount / amount) * 100000000,
        };
        if (comment != null && comment.isNotEmpty) {
          extras['comment'] = comment;
        }
        _debugLog('[INVOICE_SERVICE] Extras object: $extras');
      } else if (comment != null && comment.isNotEmpty) {
        extras = {'comment': comment};
      }
      
      // Platform-optimized endpoint ordering for different LNBits API variants
      List<Map<String, dynamic>> endpoints;
      
      if (_isAndroid) {
        // Android-optimized endpoints tested manually
        // Standard /api/v1/payments goes FIRST — same endpoint used by sendPayment(),
        // proven to preserve memo+fiat data on LNBits.
        endpoints = [
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'extra': extras,
            }
          },
          // Try LNBits LNURLP endpoint with fiat info (fallback)
          if (originalFiatCurrency != null && originalFiatAmount != null) {
            'url': '$baseUrl/lnurlp/api/v1/invoice',
            'data': {
              'amount': (amount * 1000).toString(), // LNURLP expects msat as string
              'description': effectiveMemo,
              'currency': originalFiatCurrency.toUpperCase(),
              'fiat_amount': originalFiatAmount.toString(),
              'comment': comment ?? '',
            }
          },
          // Try direct fiat fields in main payments endpoint
          if (originalFiatCurrency != null && originalFiatAmount != null) {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'fiat_currency': originalFiatCurrency.toUpperCase(),
              'fiat_amount': originalFiatAmount,
              'extra': comment != null && comment.isNotEmpty ? {'comment': comment} : null,
            }
          },
          // Try approach 2: fiat fields at root level
          if (originalFiatCurrency != null && originalFiatAmount != null) {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'fiat_currency': originalFiatCurrency,
              'fiat_amount': originalFiatAmount,
              'fiat_rate': originalFiatRate,
              'extra': comment != null && comment.isNotEmpty ? {'comment': comment} : null,
            }
          },
          // Try approach 3: using 'currency' parameter (common in some LNBits extensions)
          if (originalFiatCurrency != null && originalFiatAmount != null) {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'currency': originalFiatCurrency,
              'currency_amount': originalFiatAmount,
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'amount': amount,
              'memo': effectiveMemo,
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'description': effectiveMemo,
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'amount': amount,
              'description': effectiveMemo,
              'unit': 'sat',
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/api/v1/wallet/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/api/v1/invoices',
            'data': {
              'amount': amount,
              'memo': effectiveMemo,
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/invoice',
            'data': {
              'amount': amount,
              'memo': effectiveMemo,
              'extra': extras,
            }
          },
        ];
      } else {
        // Web/Desktop-optimized endpoints
        // Standard /api/v1/payments goes FIRST for consistent memo preservation
        endpoints = [
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'unit': 'sat',
              'extra': extras,
            }
          },
          // Try LNURLP endpoint for web with fiat info (fallback)
          if (originalFiatCurrency != null && originalFiatAmount != null) {
            'url': '$baseUrl/lnurlp/api/v1/invoice',
            'data': {
              'amount': (amount * 1000).toString(), // LNURLP expects msat as string
              'description': effectiveMemo,
              'currency': originalFiatCurrency.toUpperCase(),
              'fiat_amount': originalFiatAmount.toString(),
              'comment': comment ?? '',
            }
          },
          // Try direct fiat fields for web
          if (originalFiatCurrency != null && originalFiatAmount != null) {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'unit': 'sat',
              'fiat_currency': originalFiatCurrency.toUpperCase(),
              'fiat_amount': originalFiatAmount,
              'extra': comment != null && comment.isNotEmpty ? {'comment': comment} : null,
            }
          },
          {
            'url': '$baseUrl/node/api/v1/payments',
            'data': {
              'out': false,
              'amount': amount,
              'memo': effectiveMemo,
              'unit': 'sat',
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/api/v1/invoice',
            'data': {
              'amount': amount,
              'memo': effectiveMemo,
              'unit': 'sat',
              'extra': extras,
            }
          },
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'amount': amount,
              'memo': effectiveMemo,
              'description': effectiveMemo,
              'extra': extras,
            }
          },
        ];
      }

      Exception? lastException;
      ApiError? preferredError;

      // Try each endpoint until one works
      for (int i = 0; i < endpoints.length; i++) {
        final endpoint = endpoints[i];
        final url = endpoint['url'] as String;
        final data = endpoint['data'] as Map<String, dynamic>;
        
        try {
          _debugLog('[INVOICE_SERVICE] Trying endpoint: $url (${i + 1}/${endpoints.length})');
          _debugLog('[INVOICE_SERVICE] Data: $data');
          _debugLog('[INVOICE_SERVICE] Platform: ${_isAndroid ? "Android" : "Web/Desktop"}');
          _debugLog('[INVOICE_SERVICE] Headers (redacted): ${redactForLog(headers)}');
          
          // Special logging for fiat endpoints
          if (data.containsKey('fiat_currency') || data.containsKey('currency') || (data.containsKey('extra') && data['extra'] != null)) {
            _debugLog('[INVOICE_SERVICE] 💰 FIAT ENDPOINT ATTEMPT: Contains fiat data');
            _debugLog('[INVOICE_SERVICE] 💰 Fiat currency: ${data['fiat_currency'] ?? data['currency']}');
            _debugLog('[INVOICE_SERVICE] 💰 Fiat amount: ${data['fiat_amount'] ?? data['currency_amount']}');
            _debugLog('[INVOICE_SERVICE] 💰 Extras: ${data['extra']}');
          }

          final response = await _dio.post(
            url,
            data: data,
            options: Options(
              headers: headers,
              method: 'POST',
              responseType: ResponseType.json,
              contentType: 'application/json',
            ),
          );

          if (response.statusCode == 201 || response.statusCode == 200) {
            _debugLog('[INVOICE_SERVICE] ✅ Invoice created successfully with: $url');
            _debugLog('[INVOICE_SERVICE] Response (redacted): ${redactForLog(response.data)}');
            
            // Check if the created invoice contains our fiat information
            if (response.data is Map && response.data.containsKey('extra')) {
              _debugLog('[INVOICE_SERVICE] 💰 CREATED INVOICE EXTRA FIELD: ${response.data['extra']}');
            } else if (response.data is Map) {
              _debugLog('[INVOICE_SERVICE] ⚠️ No extra field found in created invoice response');
              _debugLog('[INVOICE_SERVICE] Available fields: ${(response.data as Map).keys.toList()}');
            }
            
            return LightningInvoice.fromJson(response.data);
          }
        } catch (e) {
          if (e is DioException) {
            final statusCode = e.response?.statusCode;
            _debugLog('[INVOICE_SERVICE] ❌ Failed $url: status=$statusCode');

            final apiError = ApiError.fromDio(
              e,
              endpoint: url,
              keyAuthenticated: true,
            );

            // A stale wallet key is actionable: retrying other routes with the
            // same key only hides it behind a generic 404.
            if (apiError.kind == ApiErrorKind.walletKeyStale) {
              throw apiError;
            }

            if (_shouldTryNextEndpoint(statusCode)) {
              preferredError = _preferApiError(preferredError, apiError);
              lastException = preferredError;
              _debugLog('[INVOICE_SERVICE] Trying next create endpoint');
              continue;
            }

            // Authentication, throttling or a server failure: definitive.
            throw apiError;
          }

          _debugLog('[INVOICE_SERVICE] ❌ Failed $url: $e');
          if (preferredError == null) {
            lastException = e is Exception ? e : Exception(e.toString());
          }
          continue;
        }
      }
      
      // All endpoints failed
      _debugLog('[INVOICE_SERVICE] ❌ All creation endpoints failed');
      if (preferredError != null) {
        throw preferredError;
      }
      if (lastException != null) {
        throw lastException;
      } else {
        throw Exception('Could not create invoice. Server does not support invoice creation.');
      }
    } on DioException catch (e) {
      _debugLog('[INVOICE_SERVICE] DioException: ${e.type}');
      throw ApiError.fromDio(e, endpoint: 'createInvoice');
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] General error: $e');
      if (e is ApiError) rethrow;
      throw Exception('Unexpected error: $e');
    }
  }

  /// Reads the current state of a payment made from this wallet.
  ///
  /// `GET /api/v1/payments/{payment_hash}` (LNbits 1.6.x and 1.7.1). The
  /// invoice key is enough: the server returns `details` for either key of
  /// the owning wallet. A successful payment answers `{"paid": true, ...}`
  /// without a top-level `status`, so `paid` is checked first.
  ///
  /// The response carries the preimage once paid, so its body is never
  /// logged. Throws on transport or HTTP errors; the caller decides whether
  /// to retry.
  Future<PaymentStatusSnapshot> getPaymentStatus({
    required String serverUrl,
    required String apiKey,
    required String paymentHash,
  }) async {
    var baseUrl = serverUrl;
    if (!baseUrl.startsWith('http')) {
      baseUrl = 'https://$baseUrl';
    }

    final response = await _dio.get(
      '$baseUrl/api/v1/payments/$paymentHash',
      options: Options(headers: {'X-API-KEY': apiKey}),
    );

    final data = response.data;
    if (data is! Map) {
      throw const FormatException('Unexpected payment status response');
    }

    final details = data['details'];
    final rawFee = details is Map ? details['fee'] : null;
    final rawStatus =
        data['status'] ?? (details is Map ? details['status'] : null);

    final String status;
    if (data['paid'] == true) {
      status = 'success';
    } else if (rawStatus?.toString().toLowerCase() == 'failed') {
      status = 'failed';
    } else {
      status = 'pending';
    }

    _debugLog('[INVOICE_SERVICE] Payment status: $status');
    return PaymentStatusSnapshot(
      status: status,
      feeMsat: rawFee is num ? rawFee.toInt() : null,
    );
  }

  /// Checks invoice status
  /// 
  /// [serverUrl] - LNBits server URL
  /// [adminKey] - Wallet admin key
  /// [paymentHash] - Invoice payment hash
  /// 
  /// Returns true if invoice has been paid
  Future<bool> checkInvoiceStatus({
    required String serverUrl,
    required String adminKey,
    required String paymentHash,
  }) async {
    try {
      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }

      final headers = {
        'X-API-KEY': adminKey,
      };

      // Try multiple endpoints to check status
      final endpoints = [
        '$baseUrl/api/v1/payments/$paymentHash',
        '$baseUrl/api/v1/wallet/payment/$paymentHash',
        '$baseUrl/node/api/v1/payments/$paymentHash',
      ];
      
      Response? response;
      for (final endpoint in endpoints) {
        try {
          _debugLog('[INVOICE_SERVICE] Trying endpoint: $endpoint');
          response = await _dio.get(endpoint, options: Options(headers: headers));
          _debugLog('[INVOICE_SERVICE] ✅ Endpoint successful: $endpoint');
          break;
        } catch (e) {
          _debugLog('[INVOICE_SERVICE] ❌ Endpoint failed: $endpoint - $e');
          continue;
        }
      }
      
      if (response == null) {
        throw Exception('Could not verify invoice status on any endpoint');
      }

      if (response.statusCode == 200) {
        final data = response.data;
        
        // Check different response formats from various LNBits implementations
        bool isPaid = false;
        
        if (data is Map && data.containsKey('paid')) {
          isPaid = data['paid'] == true;
        }
        else if (data is Map && data.containsKey('status')) {
          final status = data['status']?.toString().toLowerCase();
          isPaid = status == 'paid' || status == 'complete' || status == 'settled';
        }
        else if (data is List) {
          for (final payment in data) {
            if (payment is Map && payment['payment_hash'] == paymentHash) {
              final status = payment['status']?.toString().toLowerCase();
              isPaid = status == 'paid' || status == 'complete' || status == 'settled';
              break;
            }
          }
        }
        
        _debugLog('[INVOICE_SERVICE] Invoice status $paymentHash: ${isPaid ? "PAID" : "PENDING"}');
        _debugLog('[INVOICE_SERVICE] Datos de respuesta (redacted): ${redactForLog(data)}');
        
        return isPaid;
      } else {
        throw Exception('Error checking status: ${response.statusCode}');
      }
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error checking status: $e');
      return false;
    }
  }

  /// Decodes a BOLT11 invoice using LNBits
  /// Automatically tries multiple endpoints
  /// 
  /// [serverUrl] - LNBits server URL
  /// [invoiceKey] - Invoice/Admin key of the wallet
  /// [bolt11] - Lightning invoice to decode
  /// 
  /// Returns a [DecodedInvoice] with decoded data
  Future<DecodedInvoice> decodeBolt11({
    required String serverUrl,
    required String invoiceKey,
    required String bolt11,
  }) async {
    try {
      // Asegurar que la URL tenga HTTPS
      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }

      // Clean invoice by removing prefixes if they exist
      String cleanBolt11 = bolt11.trim();
      if (cleanBolt11.toLowerCase().startsWith('lightning:')) {
        cleanBolt11 = cleanBolt11.substring(10);
        _debugLog('[INVOICE_SERVICE] Removed "lightning:" prefix from invoice');
      }

      _debugLog('[INVOICE_SERVICE] Decoding BOLT11 invoice');
      _debugLog('[INVOICE_SERVICE] Invoice: ${cleanBolt11.substring(0, math.min(20, cleanBolt11.length))}...');

      final headers = {
        'X-API-KEY': invoiceKey,
        'Content-Type': 'application/json',
      };

      // Multiple endpoints for different LNBits implementations
      final endpoints = [
        {
          'url': '$baseUrl/api/v1/payments/decode',
          'data': {'data': cleanBolt11}
        },
        {
          'url': '$baseUrl/node/api/v1/payments/decode', 
          'data': {'data': cleanBolt11}
        },
        {
          'url': '$baseUrl/api/v1/payments/decode',
          'data': {'bolt11': cleanBolt11}
        },
        {
          'url': '$baseUrl/lnurlp/api/v1/decode',
          'data': {'payment_request': cleanBolt11}
        },
        {
          'url': '$baseUrl/decode',
          'data': {'bolt11': cleanBolt11}
        },
      ];

      Exception? lastException;
      ApiError? preferredError;

      // Try each endpoint until one works
      for (int i = 0; i < endpoints.length; i++) {
        final endpoint = endpoints[i];
        final url = endpoint['url'] as String;
        final data = endpoint['data'] as Map<String, dynamic>;
        
        try {
          _debugLog('[INVOICE_SERVICE] Trying decode: $url (${i + 1}/${endpoints.length})');

          final response = await _dio.post(
            url,
            data: data,
            options: Options(headers: headers),
          );

          if (response.statusCode == 200) {
            _debugLog('[INVOICE_SERVICE] ✅ Invoice decoded successfully with: $url');
            _debugLog('[INVOICE_SERVICE] Response (redacted): ${redactForLog(response.data)}');
            return DecodedInvoice.fromJson(response.data, cleanBolt11);
          }
        } catch (e) {
          if (e is DioException) {
            final statusCode = e.response?.statusCode;
            _debugLog('[INVOICE_SERVICE] ❌ Failed $url: status=$statusCode');

            final apiError = ApiError.fromDio(
              e,
              endpoint: url,
              keyAuthenticated: true,
            );

            // A stale wallet key is actionable: retrying other routes with the
            // same key only hides it behind a generic 404.
            if (apiError.kind == ApiErrorKind.walletKeyStale) {
              throw apiError;
            }

            if (_shouldTryNextEndpoint(statusCode)) {
              preferredError = _preferApiError(preferredError, apiError);
              lastException = preferredError;
              _debugLog('[INVOICE_SERVICE] Trying next decode endpoint');
              continue;
            }

            throw apiError;
          }

          _debugLog('[INVOICE_SERVICE] ❌ Failed $url: $e');
          if (preferredError == null) {
            lastException = e is Exception ? e : Exception(e.toString());
          }
          continue;
        }
      }
      
      // All endpoints failed
      _debugLog('[INVOICE_SERVICE] ❌ All decode endpoints failed');
      if (preferredError != null) {
        throw preferredError;
      }
      if (lastException != null) {
        throw lastException;
      } else {
        throw Exception('Could not decode invoice. Server does not support decoding.');
      }
    } on DioException catch (e) {
      _debugLog('[INVOICE_SERVICE] DioException decodificando: ${e.type}');
      throw ApiError.fromDio(e, endpoint: 'decodeInvoice');
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] General decode error: $e');
      if (e is ApiError) rethrow;
      throw Exception('Unexpected error decoding invoice: $e');
    }
  }

  /// Sends a Lightning payment using a BOLT11 invoice
  /// Automatically detects if it's a hold invoice and uses appropriate endpoint
  /// 
  /// [serverUrl] - LNBits server URL
  /// [adminKey] - Wallet admin key
  /// [bolt11] - Lightning invoice to pay
  /// 
  /// Returns payment data
  Future<Map<String, dynamic>> sendPayment({
    required String serverUrl,
    required String adminKey,
    required String bolt11,
    int? amount,
    String? memo,
    Map<String, dynamic>? extra,
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    try {
      // Asegurar que la URL tenga HTTPS
      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }

      _debugLog('[INVOICE_SERVICE] Sending Lightning payment');
      _debugLog('[INVOICE_SERVICE] Invoice: ${bolt11.substring(0, 20)}...');

      final headers = {
        'X-API-KEY': adminKey,
        'Content-Type': 'application/json',
      };

      // For amountless invoices, convert sats to millisatoshis for LNBits API
      final int? amountMsat = amount != null ? amount * 1000 : null;
      final String? trimmedMemo = memo?.trim();
      final bool hasMemo = trimmedMemo != null && trimmedMemo.isNotEmpty;
      // Fiat metadata uses the same keys LNbits writes for fiat invoices
      // (read back by TransactionInfo) and is merged with the caller's extra
      // so keys such as `comment` are kept.
      final bool hasFiat = originalFiatCurrency != null &&
          originalFiatAmount != null &&
          originalFiatAmount > 0;
      final double? fiatRate = hasFiat
          ? (originalFiatRate ??
              (amount != null ? amount / originalFiatAmount : null))
          : null;
      final Map<String, dynamic> mergedExtra = {
        if (extra != null) ...extra,
        if (hasFiat) 'fiat_currency': originalFiatCurrency,
        if (hasFiat) 'fiat_amount': originalFiatAmount,
        if (fiatRate != null && fiatRate > 0) 'fiat_rate': fiatRate,
        if (fiatRate != null && fiatRate > 0)
          'btc_rate': 100000000 / fiatRate,
      };
      final bool hasExtra = mergedExtra.isNotEmpty;

      _debugLog('[INVOICE_SERVICE] Payment amount: ${amount != null ? "$amount sats ($amountMsat msat)" : "from invoice"}');

      // Platform-optimized endpoints for payment processing
      List<Map<String, dynamic>> endpoints;

      if (_isAndroid) {
        // Android-optimized payment endpoints tested
        endpoints = [
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': true,
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
              if (hasMemo) 'memo': trimmedMemo,
              if (hasExtra) 'extra': mergedExtra,
            }
          },
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
              if (hasMemo) 'memo': trimmedMemo,
              if (hasExtra) 'extra': mergedExtra,
            }
          },
          {
            'url': '$baseUrl/api/v1/pay',
            'data': {
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
          {
            'url': '$baseUrl/payments',
            'data': {
              'out': true,
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
          {
            'url': '$baseUrl/pay',
            'data': {
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
          {
            'url': '$baseUrl/api/v1/wallet/payments',
            'data': {
              'out': true,
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
          // Hold invoice endpoints for special invoices (RoboSats, P2P bots, etc.)
          {
            'url': '$baseUrl/hodlvoice/api/v1/pay',
            'data': {
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
          {
            'url': '$baseUrl/api/v1/payments/hodl',
            'data': {
              'out': true,
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
        ];
      } else {
        // Web/Desktop-optimized payment endpoints
        endpoints = [
          // Try with millisatoshis first (LNBits standard)
          {
            'url': '$baseUrl/api/v1/payments',
            'data': {
              'out': true,
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
              if (hasMemo) 'memo': trimmedMemo,
              if (hasExtra) 'extra': mergedExtra,
            }
          },
          {
            'url': '$baseUrl/node/api/v1/payments',
            'data': {
              'out': true,
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
              if (hasMemo) 'memo': trimmedMemo,
              if (hasExtra) 'extra': mergedExtra,
            }
          },
          // Hold invoice endpoints
          {
            'url': '$baseUrl/hodlvoice/api/v1/pay',
            'data': {
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
          {
            'url': '$baseUrl/api/v1/payments/hodl',
            'data': {
              'out': true,
              'bolt11': bolt11,
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
          {
            'url': '$baseUrl/api/v1/hodl',
            'data': {
              'bolt11': bolt11,
              'action': 'pay',
              if (amountMsat != null) 'amount': amountMsat,
            }
          },
        ];
      }

      Exception? lastException;
      
      // Try each endpoint until one works
      for (int i = 0; i < endpoints.length; i++) {
        final endpoint = endpoints[i];
        final url = endpoint['url'] as String;
        final data = endpoint['data'] as Map<String, dynamic>;
        
        try {
          _debugLog('[INVOICE_SERVICE] Trying endpoint $url (${i + 1}/${endpoints.length})');
          _debugLog('[INVOICE_SERVICE] Data: ${redactForLog(data)}');
          _debugLog('[INVOICE_SERVICE] Platform: ${_isAndroid ? "Android" : "Web/Desktop"}');
          _debugLog('[INVOICE_SERVICE] Headers (redacted): ${redactForLog(headers)}');

          final response = await _dio.post(
            url,
            data: data,
            options: Options(
              headers: headers,
              method: 'POST',
              responseType: ResponseType.json,
              contentType: 'application/json',
            ),
          );

          if (response.statusCode == 201 || response.statusCode == 200) {
            _debugLog('[INVOICE_SERVICE] ✅ Payment sent successfully with: $url');
            _debugLog('[INVOICE_SERVICE] Response (redacted): ${redactForLog(response.data)}');
            return response.data;
          }
        } catch (e) {
          _debugLog('[INVOICE_SERVICE] ❌ Failed $url: $e');
          lastException = e is Exception ? e : Exception(e.toString());

          // On 404 the endpoint doesn't exist at this URL — try the next fallback.
          if (e is DioException && e.response?.statusCode == 404) {
            _debugLog('[INVOICE_SERVICE] 404 - Endpoint not available: $url');
            continue;
          }

          // Any other DioException (server response like 400/401/402/520/...
          // or transport-level error without response such as timeout or
          // connectionError) must stop immediately: retrying other paths on
          // the same server masks timeouts and risks duplicate payment sends.
          if (e is DioException) {
            throw PaymentError.fromDio(e);
          }

          rethrow;
        }
      }
      
      // All endpoints failed
      _debugLog('[INVOICE_SERVICE] ❌ All endpoints failed');
      if (lastException != null) {
        throw lastException;
      } else {
        throw Exception('Server error: Could not process payment');
      }
    } on DioException catch (e) {
      _debugLog('[INVOICE_SERVICE] DioException enviando pago: ${e.type}');
      _debugLog('[INVOICE_SERVICE] Error: ${e.message}');
      _debugLog('[INVOICE_SERVICE] Response (redacted): ${redactForLog(e.response?.data)}');
      throw PaymentError.fromDio(e);
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] General payment error: $e');
      if (e is PaymentError) rethrow;
      throw Exception('Unexpected error sending payment: $e');
    }
  }

  /// Sends payment to a Lightning Address using LNBits native endpoint
  /// 
  /// [serverUrl] - LNBits server URL
  /// [adminKey] - Wallet admin key
  /// [lightningAddress] - Target Lightning Address (user@domain.com)
  /// [amountSats] - Amount in satoshis
  /// [comment] - Optional comment
  /// [invoiceKey] - Wallet invoice key, used only to decode the payee's
  ///   invoice in the client-side flow; the admin key is used when absent
  ///
  /// `POST /api/v1/payments/lnurl` changed its body in LNbits 1.3: it takes
  /// `res` or `lnurl` and has no field for client metadata. The legacy body
  /// sent here (`callback`, `description_hash`, `description`) is answered
  /// with 400 `Missing LNURL or LnurlPayResponse data.` before LNbits contacts
  /// the payee. In that case the LNURL-pay flow is completed by the client and
  /// the invoice is paid through `POST /api/v1/payments`, which stores `extra`
  /// (comment and original fiat amount).
  ///
  /// Returns payment data
  Future<Map<String, dynamic>> sendPaymentToLightningAddress({
    required String serverUrl,
    required String adminKey,
    required String lightningAddress,
    required int amountSats,
    String? comment,
    String? invoiceKey,
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    // Set once the pay request is fetched and validated, so the client-side
    // flow can reuse it.
    Map<String, dynamic>? payRequest;
    try {
      _debugLog('[INVOICE_SERVICE] 🚀 Sending payment to Lightning Address using native LNBits API');
      _debugLog('[INVOICE_SERVICE] Address: $lightningAddress');
      _debugLog('[INVOICE_SERVICE] Amount: $amountSats sats');

      String baseUrl = serverUrl;
      if (!baseUrl.startsWith('http')) {
        baseUrl = 'https://$baseUrl';
      }

      // Step 1: Resolve Lightning Address to get LNURL-pay metadata
      final addressParts = lightningAddress.split('@');
      if (addressParts.length != 2) {
        throw Exception('Invalid Lightning Address. Must have format: user@domain.com');
      }
      
      final username = addressParts[0];
      final domain = addressParts[1];
      
      _debugLog('[INVOICE_SERVICE] Resolving: $username@$domain');
      
      // Get LNURL-pay metadata from domain
      final metadataUrl = 'https://$domain/.well-known/lnurlp/$username';
      _debugLog('[INVOICE_SERVICE] Getting metadata from: $metadataUrl');
      
      final metadataResponse = await _dio.get(metadataUrl);
      
      if (metadataResponse.statusCode != 200) {
        throw Exception('Error getting Lightning Address metadata (${metadataResponse.statusCode})');
      }
      
      final metadata = metadataResponse.data as Map<String, dynamic>;
      
      // Validate it's a valid LNURL-pay endpoint
      if (metadata['tag'] != 'payRequest') {
        throw Exception('Lightning Address is not valid for payments');
      }
      
      // Validate amount limits
      final minSendable = metadata['minSendable'] as int;
      final maxSendable = metadata['maxSendable'] as int;
      final amountMsat = amountSats * 1000;
      
      if (amountMsat < minSendable) {
        throw Exception('Minimum amount: ${minSendable ~/ 1000} sats');
      }
      if (amountMsat > maxSendable) {
        throw Exception('Maximum amount: ${maxSendable ~/ 1000} sats');
      }
      
      payRequest = metadata;

      // Calculate description_hash according to LNURL-pay protocol
      final metadataString = metadata['metadata'] as String;
      final bytes = utf8.encode(metadataString);
      final hash = sha256.convert(bytes);

      final trimmedComment = comment?.trim() ?? '';
      final lnurlComment = _sanitizeLnurlComment(
        trimmedComment,
        metadata['commentAllowed'],
      );
      final paymentDescription =
          trimmedComment.isNotEmpty
              ? trimmedComment
              : 'Payment to $lightningAddress';
      
      _debugLog('[INVOICE_SERVICE] Processed metadata:');
      _debugLog('[INVOICE_SERVICE] - Callback: ${metadata['callback']}');
      _debugLog('[INVOICE_SERVICE] - Min/Max: ${minSendable ~/ 1000}/${maxSendable ~/ 1000} sats');
      _debugLog('[INVOICE_SERVICE] - Description hash: ${hash.toString()}');
      
      // Step 2: Use native LNBits endpoint /api/v1/payments/lnurl
      final response = await _dio.post(
        '$baseUrl/api/v1/payments/lnurl',
        data: {
          'description_hash': hash.toString(),
          'callback': metadata['callback'],
          'amount': amountMsat,
          if (lnurlComment.isNotEmpty) 'comment': lnurlComment,
          'description': paymentDescription,
        },
        options: Options(
          headers: {
            'X-API-KEY': adminKey,
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        _debugLog('[INVOICE_SERVICE] ✅ Payment sent successfully using native LNBits API');
        _debugLog('[INVOICE_SERVICE] Response (redacted): ${redactForLog(response.data)}');
        return response.data;
      } else {
        throw Exception('Payment error: ${response.statusCode} - ${response.data}');
      }
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] ❌ Error sending payment to Lightning Address: $e');

      // LNbits 1.3+ rejected the legacy body: nothing was paid, so complete
      // the flow here.
      if (payRequest != null && _isLegacyLnurlBodyRejected(e)) {
        _debugLog('[INVOICE_SERVICE] 🔄 Legacy LNURL body rejected, paying through the callback');
        return await _payLnurlPayRequest(
          payRequest: payRequest,
          serverUrl: serverUrl,
          adminKey: adminKey,
          invoiceKey: invoiceKey,
          lightningAddress: lightningAddress,
          amountSats: amountSats,
          comment: comment,
          originalFiatCurrency: originalFiatCurrency,
          originalFiatAmount: originalFiatAmount,
          originalFiatRate: originalFiatRate,
        );
      }
      
      // Fallback: Try manual method if native endpoint fails
      if (e.toString().contains('404') || e.toString().contains('405')) {
        _debugLog('[INVOICE_SERVICE] 🔄 Native endpoint not available, using manual method...');
        return await _sendPaymentToLightningAddressManual(
          serverUrl: serverUrl,
          adminKey: adminKey,
          lightningAddress: lightningAddress,
          amountSats: amountSats,
          comment: comment,
          originalFiatCurrency: originalFiatCurrency,
          originalFiatAmount: originalFiatAmount,
          originalFiatRate: originalFiatRate,
        );
      }
      
      rethrow;
    }
  }

  /// Detail LNbits 1.3+ answers when `POST /api/v1/payments/lnurl` receives
  /// neither `res` nor `lnurl`. It is the first check of the handler, before
  /// the payee is contacted or anything is paid.
  static const String _legacyLnurlBodyRejectedDetail =
      'Missing LNURL or LnurlPayResponse data';

  /// Matches on the response body rather than the status code, because a
  /// proxy in front of LNbits can replace the 400.
  bool _isLegacyLnurlBodyRejected(Object error) {
    final detail = error is DioException
        ? ApiError.extractDetail(error.response?.data)
        : null;
    return (detail ?? error.toString())
        .contains(_legacyLnurlBodyRejectedDetail);
  }

  /// Completes an LNURL-pay request (LUD-06) on the client: asks the payee's
  /// callback for an invoice, checks that it is for the requested amount and
  /// pays it through `POST /api/v1/payments`.
  Future<Map<String, dynamic>> _payLnurlPayRequest({
    required Map<String, dynamic> payRequest,
    required String serverUrl,
    required String adminKey,
    required String lightningAddress,
    required int amountSats,
    String? invoiceKey,
    String? comment,
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    final amountMsat = amountSats * 1000;
    final trimmedComment = comment?.trim() ?? '';
    final lnurlComment = _sanitizeLnurlComment(
      trimmedComment,
      payRequest['commentAllowed'],
    );

    final callbackResponse = await _dio.get(
      payRequest['callback'] as String,
      queryParameters: {
        'amount': amountMsat.toString(),
        if (lnurlComment.isNotEmpty) 'comment': lnurlComment,
      },
    );
    final callbackData = callbackResponse.data;
    if (callbackData is! Map) {
      throw Exception('Error generating invoice from Lightning Address');
    }
    if (callbackData['status'] == 'ERROR') {
      throw Exception(
        'Lightning Address error: ${callbackData['reason'] ?? 'unknown'}',
      );
    }
    final bolt11 = callbackData['pr'];
    if (bolt11 is! String || bolt11.isEmpty) {
      throw Exception('Error generating invoice from Lightning Address');
    }

    // LUD-06: the invoice must be for exactly the amount the user confirmed.
    final decoded = await decodeBolt11(
      serverUrl: serverUrl,
      invoiceKey: invoiceKey ?? adminKey,
      bolt11: bolt11,
    );
    if (decoded.amount != BigInt.from(amountMsat)) {
      throw Exception(
        'Lightning Address returned an invoice for a different amount',
      );
    }

    return sendPayment(
      serverUrl: serverUrl,
      adminKey: adminKey,
      bolt11: bolt11,
      memo: trimmedComment.isNotEmpty
          ? trimmedComment
          : 'Payment to $lightningAddress',
      extra: trimmedComment.isNotEmpty ? {'comment': trimmedComment} : null,
      originalFiatCurrency: originalFiatCurrency,
      originalFiatAmount: originalFiatAmount,
      originalFiatRate: originalFiatRate,
    );
  }

  /// Manual fallback method for Lightning Address
  /// Used when native endpoint /api/v1/payments/lnurl is not available
  Future<Map<String, dynamic>> _sendPaymentToLightningAddressManual({
    required String serverUrl,
    required String adminKey,
    required String lightningAddress,
    required int amountSats,
    String? comment,
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    try {
      _debugLog('[INVOICE_SERVICE] 🔧 Using manual method for Lightning Address');
      
      // Resolve Lightning Address to BOLT11
      final bolt11 = await _resolveLightningAddressToBolt11(
        lightningAddress: lightningAddress,
        amountSats: amountSats,
        comment: comment,
        currentServerUrl: serverUrl,
      );

      _debugLog('[INVOICE_SERVICE] BOLT11 obtained, sending payment...');

      // Send payment using standard BOLT11 payment method, preserving the note
      // on the sender's outgoing payment record in LNBits.
      final trimmedComment = comment?.trim() ?? '';
      return await sendPayment(
        serverUrl: serverUrl,
        adminKey: adminKey,
        bolt11: bolt11,
        memo: trimmedComment.isNotEmpty
            ? trimmedComment
            : 'Payment to $lightningAddress',
        extra: trimmedComment.isNotEmpty ? {'comment': trimmedComment} : null,
        originalFiatCurrency: originalFiatCurrency,
        originalFiatAmount: originalFiatAmount,
        originalFiatRate: originalFiatRate,
      );
    } catch (e) {
      if (e.toString().contains('CORS') || e.toString().contains('XMLHttpRequest')) {
        throw Exception('External Lightning Address not available from web browser due to CORS restrictions. Use mobile app for external payments.');
      } else {
        throw Exception('Error processing Lightning Address: $e');
      }
    }
  }

  /// Sends payment to an LNURL by first resolving to BOLT11
  /// 
  /// [serverUrl] - LNBits server URL
  /// [adminKey] - Wallet admin key
  /// [lnurl] - Target LNURL (lnurl1... format)
  /// [amountSats] - Amount in satoshis
  /// [comment] - Optional comment
  /// 
  /// Returns payment data
  Future<Map<String, dynamic>> sendPaymentToLNURL({
    required String serverUrl,
    required String adminKey,
    required String lnurl,
    required int amountSats,
    String? comment,
    String? originalFiatCurrency,
    double? originalFiatAmount,
    double? originalFiatRate,
  }) async {
    try {
      _debugLog('[INVOICE_SERVICE] Resolving LNURL: ${lnurl.substring(0, 20)}...');
      _debugLog('[INVOICE_SERVICE] Amount: $amountSats sats');

      // Step 1: Resolve LNURL to BOLT11
      final bolt11 = await _resolveLNURLToBolt11(
        lnurl: lnurl,
        amountSats: amountSats,
        comment: comment,
      );

      _debugLog('[INVOICE_SERVICE] BOLT11 obtained, sending payment...');

      // Step 2: Pay the BOLT11 invoice, preserving the note on the sender's
      // outgoing payment record (LNURL BOLT11 invoices carry a description_hash
      // rather than plain-text description, so LNBits leaves memo empty unless
      // passed explicitly).
      final trimmedComment = comment?.trim() ?? '';
      return await sendPayment(
        serverUrl: serverUrl,
        adminKey: adminKey,
        bolt11: bolt11,
        memo: trimmedComment.isNotEmpty ? trimmedComment : null,
        extra: trimmedComment.isNotEmpty ? {'comment': trimmedComment} : null,
        originalFiatCurrency: originalFiatCurrency,
        originalFiatAmount: originalFiatAmount,
        originalFiatRate: originalFiatRate,
      );
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error sending payment to LNURL: $e');
      rethrow;
    }
  }

  String _sanitizeLnurlComment(String trimmedComment, dynamic commentAllowed) {
    if (trimmedComment.isEmpty) return '';
    // Per LUD-12, an absent, non-integer, or non-positive commentAllowed means
    // the recipient does not accept comments.
    if (commentAllowed is! int || commentAllowed <= 0) return '';
    final runes = trimmedComment.runes;
    if (runes.length > commentAllowed) {
      return String.fromCharCodes(runes.take(commentAllowed));
    }
    return trimmedComment;
  }

  /// Resolves a Lightning Address to a BOLT11 invoice
  /// 
  /// [lightningAddress] - Lightning Address (user@domain.com)
  /// [amountSats] - Amount in satoshis
  /// [comment] - Optional comment
  /// [currentServerUrl] - Current server URL for comparison
  /// 
  /// Returns a BOLT11 invoice ready to pay
  Future<String> _resolveLightningAddressToBolt11({
    required String lightningAddress,
    required int amountSats,
    String? comment,
    String? currentServerUrl,
  }) async {
    try {
      _debugLog('[INVOICE_SERVICE] Resolving Lightning Address: $lightningAddress');
      
      final parts = lightningAddress.split('@');
      if (parts.length != 2) {
        throw Exception('Invalid Lightning Address');
      }
      
      final username = parts[0];
      final domain = parts[1];
      
        final isWeb = kIsWeb;
      
      // Check if it's external domain on web - exit immediately to avoid CORS
      if (isWeb && currentServerUrl != null) {
        final serverUri = Uri.parse(currentServerUrl.startsWith('http') ? currentServerUrl : 'https://$currentServerUrl');
        final serverDomain = serverUri.host;
        
        if (!domain.contains(serverDomain) && !serverDomain.contains(domain)) {
          _debugLog('[INVOICE_SERVICE] 🙅 External domain detected on web: $domain != $serverDomain');
          throw Exception('External Lightning Address ($domain) not available from web browser due to CORS restrictions.\n\nOptions:\n1. Use mobile app\n2. Request BOLT11 invoice directly\n3. Use Lightning Address from same server ($serverDomain)');
        }
      }
      
      // Try multiple Lightning Address resolution endpoints
      final urls = [
        'https://$domain/.well-known/lnurlpay/$username',  // Standard LNURL-pay (LUD-16)
        'https://$domain/.well-known/lnaddress/$username', // Standard Lightning Address
        'https://$domain/lnurlp/api/v1/well-known/$username', // LNBits format
        'https://$domain/.well-known/lightning/$username',    // Legacy format
        'https://$domain/lnaddress/api/v1/$username',         // Direct API
        'https://$domain/api/v1/lnurlp/pay/$username',        // Alternative API
        // Specific endpoints for known servers
        if (domain.contains('cubabitcoin.org')) 'https://$domain/lnurlp/$username',
        if (domain.contains('btclake.com')) 'https://$domain/.well-known/lnurl/$username',
      ].where((url) => url != null).cast<String>().toList();
      
      _debugLog('[INVOICE_SERVICE] 🌍 Resolving ${isWeb ? "WEB" : "MOBILE"}: $lightningAddress ($domain)');
      
      Map<String, dynamic>? metadata;
      String? workingUrl;
      
      for (final url in urls) {
        try {
          _debugLog('[INVOICE_SERVICE] Trying resolution: $url');
          _debugLog('[INVOICE_SERVICE] Platform: ${_isAndroid ? "Android" : "Web/Desktop"}');
          
          // Create specific client for external request
          final externalDio = Dio();
          externalDio.options.connectTimeout = _isAndroid 
              ? const Duration(seconds: 20) 
              : const Duration(seconds: 15);
          externalDio.options.receiveTimeout = _isAndroid 
              ? const Duration(seconds: 20) 
              : const Duration(seconds: 15);
          externalDio.options.headers['User-Agent'] = AppInfoService.getUserAgent();
          externalDio.options.headers['Accept'] = 'application/json';
          
          _configureProxyForDio(externalDio);
          
          if (_isAndroid) {
            externalDio.options.headers['Cache-Control'] = 'no-cache';
            externalDio.options.followRedirects = true;
            externalDio.options.maxRedirects = 3;
          }
          
          final response = await externalDio.get(url);
          
          if (response.statusCode == 200 && response.data is Map) {
            final data = response.data as Map<String, dynamic>;
            if (data.containsKey('callback') && data['tag'] == 'payRequest') {
              metadata = data;
              workingUrl = url;
              _debugLog('[INVOICE_SERVICE] ✅ Resolution successful with: $url');
              externalDio.close();
              break;
            } else {
              _debugLog('[INVOICE_SERVICE] ❌ Response is not valid LNURL-pay: $data');
            }
          }
          externalDio.close();
        } catch (e) {
          _debugLog('[INVOICE_SERVICE] ❌ Error with $url: ${e.toString()}');
          if (e.toString().contains('CORS') || e.toString().contains('blocked')) {
            _debugLog('[INVOICE_SERVICE] 🚫 CORS error detected - external server blocks web requests');
          }
          continue;
        }
      }
      
      if (metadata == null) {
        throw Exception('Could not resolve Lightning Address: $lightningAddress.\n\nVerify that:\n1. The address is valid\n2. The server supports Lightning Address\n3. You have internet connection');
      }
      
      // Validate amount
      final minSendable = metadata['minSendable'] as int;
      final maxSendable = metadata['maxSendable'] as int;
      final amountMsat = amountSats * 1000;
      
      if (amountMsat < minSendable) {
        throw Exception('Minimum amount: ${minSendable ~/ 1000} sats');
      }
      if (amountMsat > maxSendable) {
        throw Exception('Maximum amount: ${maxSendable ~/ 1000} sats');
      }
      
      // Generate invoice using callback
      final callbackUrl = metadata['callback'] as String;
      final params = {'amount': amountMsat.toString()};
      final lnurlComment = _sanitizeLnurlComment(
        comment?.trim() ?? '',
        metadata['commentAllowed'],
      );
      if (lnurlComment.isNotEmpty) {
        params['comment'] = lnurlComment;
      }
      
      _debugLog('[INVOICE_SERVICE] Generating invoice from callback: $callbackUrl');
      
      // Use external client for callback as well
      final callbackDio = Dio();
      callbackDio.options.connectTimeout = const Duration(seconds: 15);
      callbackDio.options.receiveTimeout = const Duration(seconds: 15);
      callbackDio.options.headers['User-Agent'] = AppInfoService.getUserAgent();
      callbackDio.options.headers['Accept'] = 'application/json';
      
      _configureProxyForDio(callbackDio);
      
      try {
        final callbackResponse = await callbackDio.get(callbackUrl, queryParameters: params);
        
        if (callbackResponse.statusCode == 200) {
          final callbackData = callbackResponse.data;
          if (callbackData['pr'] != null) {
            final bolt11 = callbackData['pr'] as String;
            _debugLog('[INVOICE_SERVICE] ✅ BOLT11 generated successfully');
            callbackDio.close();
            return bolt11;
          }
        }
        callbackDio.close();
      } catch (e) {
        callbackDio.close();
        _debugLog('[INVOICE_SERVICE] Callback error: $e');
        rethrow;
      }
      
      throw Exception('Error generating invoice from Lightning Address');
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error resolving Lightning Address: $e');
      rethrow;
    }
  }

  /// Resolves an LNURL to a BOLT11 invoice
  /// 
  /// [lnurl] - LNURL (lnurl1... format)
  /// [amountSats] - Amount in satoshis
  /// [comment] - Optional comment
  /// 
  /// Returns a BOLT11 invoice ready to pay
  Future<String> _resolveLNURLToBolt11({
    required String lnurl,
    required int amountSats,
    String? comment,
  }) async {
    try {
      _debugLog('[INVOICE_SERVICE] Resolving LNURL: ${lnurl.substring(0, 20)}...');
      
      // Decode LNURL (bech32) to URL
      final url = _decodeLNURL(lnurl);
      _debugLog('[INVOICE_SERVICE] Decoded URL: $url');
      
      // Create specific client for LNURL as well
      final lnurlDio = Dio();
      lnurlDio.options.connectTimeout = const Duration(seconds: 15);
      lnurlDio.options.receiveTimeout = const Duration(seconds: 15);
      lnurlDio.options.headers['User-Agent'] = AppInfoService.getUserAgent();
      lnurlDio.options.headers['Accept'] = 'application/json';
      
      _configureProxyForDio(lnurlDio);
      
      _debugLog('[INVOICE_SERVICE] Making GET request to: $url');
      _debugLog('[INVOICE_SERVICE] Headers (redacted): ${redactForLog(lnurlDio.options.headers)}');
      
      // Get LNURL-pay metadata
      final response = await lnurlDio.get(url);
      lnurlDio.close();
      if (response.statusCode != 200 || response.data is! Map) {
        throw Exception('Error getting LNURL metadata');
      }
      
      final metadata = response.data as Map<String, dynamic>;
      if (metadata['tag'] != 'payRequest') {
        throw Exception('LNURL is not for payments');
      }
      
      // Validate amount
      final minSendable = metadata['minSendable'] as int;
      final maxSendable = metadata['maxSendable'] as int;
      final amountMsat = amountSats * 1000;
      
      if (amountMsat < minSendable) {
        throw Exception('Minimum amount: ${minSendable ~/ 1000} sats');
      }
      if (amountMsat > maxSendable) {
        throw Exception('Maximum amount: ${maxSendable ~/ 1000} sats');
      }
      
      // Generate invoice using callback
      final callbackUrl = metadata['callback'] as String;
      final params = {'amount': amountMsat.toString()};
      final lnurlComment = _sanitizeLnurlComment(
        comment?.trim() ?? '',
        metadata['commentAllowed'],
      );
      if (lnurlComment.isNotEmpty) {
        params['comment'] = lnurlComment;
      }
      
      _debugLog('[INVOICE_SERVICE] Generating invoice from callback: $callbackUrl');
      final callbackResponse = await _dio.get(callbackUrl, queryParameters: params);
      
      if (callbackResponse.statusCode == 200) {
        final callbackData = callbackResponse.data;
        if (callbackData['pr'] != null) {
          return callbackData['pr'] as String;
        }
      }
      
      throw Exception('Error generating invoice from LNURL');
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error resolving LNURL: $e');
      rethrow;
    }
  }

  /// Decodes LNURL (bech32) to URL
  String _decodeLNURL(String lnurl) {
    try {
      _debugLog('[INVOICE_SERVICE] Decoding LNURL: ${lnurl.substring(0, 20)}...');
      
      String normalized = lnurl.toLowerCase().trim();
      
      if (!normalized.startsWith('lnurl1')) {
        throw Exception('LNURL must start with lnurl1');
      }
      
      String data = normalized.substring(6);
      
      // Basic bech32 decoding implementation
      final decoded = _bech32Decode(data);
      final url = String.fromCharCodes(decoded);
      
      _debugLog('[INVOICE_SERVICE] Decoded URL: $url');
      return url;
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error decoding LNURL: $e');
      throw Exception('Error decoding LNURL: $e');
    }
  }

  /// Basic bech32 decoding for LNURL
  List<int> _bech32Decode(String data) {
    const charset = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';
    
    try {
      _debugLog('[INVOICE_SERVICE] Decoding data: $data');
      
      // Convert characters to 5-bit values
      final values = data.split('').map((char) {
        final index = charset.indexOf(char);
        if (index == -1) throw Exception('Invalid character in LNURL: $char');
        return index;
      }).toList();
      
      _debugLog('[INVOICE_SERVICE] 5-bit values: ${values.length} elements');
      
      // Last 6 characters are checksum in bech32
      if (values.length < 6) {
        throw Exception('LNURL too short to have valid checksum');
      }
      
      // Remove checksum (last 6 elements) to get only data
      final dataValues = values.sublist(0, values.length - 6);
      _debugLog('[INVOICE_SERVICE] Data without checksum: ${dataValues.length} elements');
      
      // Convert from 5-bit to 8-bit
      final decoded = _convertBits(dataValues, 5, 8, false);
      if (decoded == null || decoded.isEmpty) {
        throw Exception('Error converting bits from 5 to 8');
      }
      
      _debugLog('[INVOICE_SERVICE] Decoded data: ${decoded.length} bytes');
      return decoded;
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Detailed bech32 error: $e');
      throw Exception('Error in bech32 decoding: $e');
    }
  }

  /// Converts bits between different bases
  List<int>? _convertBits(List<int> data, int fromBits, int toBits, bool pad) {
    var acc = 0;
    var bits = 0;
    final result = <int>[];
    final maxv = (1 << toBits) - 1;
    final maxAcc = (1 << (fromBits + toBits - 1)) - 1;
    
    for (final value in data) {
      if (value < 0 || (value >> fromBits) != 0) {
        return null;
      }
      acc = ((acc << fromBits) | value) & maxAcc;
      bits += fromBits;
      
      while (bits >= toBits) {
        bits -= toBits;
        result.add((acc >> bits) & maxv);
      }
    }
    
    if (pad) {
      if (bits > 0) {
        result.add((acc << (toBits - bits)) & maxv);
      }
    } else if (bits >= fromBits || ((acc << (toBits - bits)) & maxv) != 0) {
      return null;
    }
    
    return result;
  }

  /// Detects if an invoice is a hold invoice based on known patterns
  /// 
  /// [bolt11] - Lightning invoice to analyze
  /// 
  /// Returns true if it's likely a hold invoice
  bool _isHoldInvoice(String bolt11) {
    try {
      // Hold invoices often have specific characteristics:
      // - May have specific descriptions
      // - Usually have different metadata
      // - For now, we use basic heuristics
      
      final lowerBolt11 = bolt11.toLowerCase();
      
      // Known patterns of hold invoices
      final holdPatterns = [
        'hodl',
        'hold',
        'escrow',
        'conditional',
        'pending',
        'order #',        // Order patterns (RoboSats, etc)
        'robosats',       // RoboSats specifically
        'lnp2p',          // LNP2P bot
        'lnp2pbot',       // LNP2P bot specifically
        'mostrop2p',      // Mostro P2P
        'mostro',         // Mostro
        'sell btc',       // Sell orders
        'buy btc',        // Buy orders
        'will freeze',    // Common text in hold invoices
        'locked',         // Locked bitcoin
        'reserved',       // Reserved bitcoin
      ];
      
      // Check if invoice contains hold invoice patterns
      for (final pattern in holdPatterns) {
        if (lowerBolt11.contains(pattern)) {
          _debugLog('[INVOICE_SERVICE] 🔒 Hold invoice detected by pattern: $pattern');
          return true;
        }
      }
      
      _debugLog('[INVOICE_SERVICE] 📄 Standard invoice detected');
      return false;
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error detecting invoice type: $e');
      return false; // Assume standard invoice on error
    }
  }

  /// Analyzes a decoded invoice to determine if it's a hold invoice
  /// 
  /// [decodedData] - Decoded invoice data
  /// 
  /// Returns true if it's a hold invoice
  bool _isHoldInvoiceFromDecoded(Map<String, dynamic> decodedData) {
    try {
      // Check specific fields of hold invoices
      if (decodedData.containsKey('payment_hash')) {
        final description = decodedData['description']?.toString()?.toLowerCase() ?? '';
        final memo = decodedData['memo']?.toString()?.toLowerCase() ?? '';
        
        // Expanded patterns for hold invoice detection
        final holdPatterns = [
          'hodl', 'hold', 'escrow', 'conditional', 'pending',
          'order #', 'robosats', 'lnp2p', 'lnp2pbot', 'mostrop2p', 'mostro',
          'sell btc', 'buy btc', 'will freeze', 'locked', 'reserved'
        ];
        
        for (final pattern in holdPatterns) {
          if (description.contains(pattern) || memo.contains(pattern)) {
            _debugLog('[INVOICE_SERVICE] 🔒 Hold invoice detected in description/memo: $pattern');
            return true;
          }
        }
      }
      
      // Check if it has specific metadata of hold invoices
      if (decodedData.containsKey('route_hints') && 
          decodedData['route_hints'] is List &&
          (decodedData['route_hints'] as List).isEmpty) {
        // Hold invoices sometimes don't have route hints
        return true;
      }
      
      return false;
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error analyzing decoded invoice: $e');
      return false;
    }
  }

  /// Public method to validate Lightning Address
  /// Verifies it has the correct format user@domain.com
  static bool isValidLightningAddress(String address) {
    final parts = address.split('@');
    if (parts.length != 2) return false;
    
    final username = parts[0];
    final domain = parts[1];
    
    if (username.isEmpty) return false;
    if (!domain.contains('.')) return false;
    if (domain.endsWith('.')) return false;
    
    return true;
  }
  
  bool _isValidLightningAddress(String address) {
    return InvoiceService.isValidLightningAddress(address);
  }

  /// Checks if Lightning Address is from the same domain as the server
  bool _isSameDomain(String lightningAddress, String serverUrl) {
    try {
      final addressDomain = lightningAddress.split('@')[1];
      final serverUri = Uri.parse(serverUrl.startsWith('http') ? serverUrl : 'https://$serverUrl');
      final serverDomain = serverUri.host;
      
      return addressDomain.toLowerCase() == serverDomain.toLowerCase();
    } catch (e) {
      return false;
    }
  }

  /// Gets information about an LNURL-withdraw voucher without claiming it
  /// 
  /// [lnurl] - LNURL-withdraw voucher code
  /// 
  /// Returns voucher information for user confirmation
  Future<Map<String, dynamic>> getVoucherInfo({
    required String lnurl,
  }) async {
    try {
      _debugLog('[INVOICE_SERVICE] Getting LNURL-withdraw voucher info');
      _debugLog('[INVOICE_SERVICE] LNURL: ${lnurl.substring(0, 20)}...');
      
      // Step 1: Decode LNURL to get the actual URL
      final url = _decodeLNURL(lnurl);
      _debugLog('[INVOICE_SERVICE] Decoded URL: $url');
      
      // Step 2: GET the voucher metadata
      final metadataResponse = await _dio.get(url);
      
      if (metadataResponse.statusCode != 200) {
        throw Exception('Error obteniendo metadata del voucher (${metadataResponse.statusCode})');
      }
      
      final metadata = metadataResponse.data as Map<String, dynamic>;
      _debugLog('[INVOICE_SERVICE] Voucher metadata: $metadata');
      
      // Step 3: Validate it's a withdraw request
      if (metadata['tag'] != 'withdrawRequest') {
        throw Exception('El código no es un voucher válido (tag: ${metadata['tag']})');
      }
      
      // Step 4: Extract voucher details
      final minWithdrawable = metadata['minWithdrawable'] as int;
      final maxWithdrawable = metadata['maxWithdrawable'] as int;
      final callback = metadata['callback'] as String;
      final k1 = metadata['k1'] as String;
      final defaultDescription = metadata['defaultDescription'] as String? ?? 'Voucher LNURL-withdraw';
      
      final minSats = minWithdrawable ~/ 1000;
      final maxSats = maxWithdrawable ~/ 1000;
      
      _debugLog('[INVOICE_SERVICE] Voucher info - Min: $minSats sats, Max: $maxSats sats');
      _debugLog('[INVOICE_SERVICE] Description: $defaultDescription');
      
      return {
        'valid': true,
        'minWithdrawable': minWithdrawable,
        'maxWithdrawable': maxWithdrawable,
        'minSats': minSats,
        'maxSats': maxSats,
        'callback': callback,
        'k1': k1,
        'description': defaultDescription,
        'lnurl': lnurl,
        // Check if it's a fixed amount or range
        'isFixedAmount': minWithdrawable == maxWithdrawable,
      };
      
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error obteniendo info de voucher: $e');
      
      // Analyze the error and throw a specific exception type
      final errorAnalysis = _analyzeVoucherError(e);
      throw VoucherException(errorAnalysis['type']!, errorAnalysis['technical']!);
    }
  }

  /// Claims an LNURL-withdraw voucher after user confirmation
  /// 
  /// [voucherInfo] - Voucher information from getVoucherInfo
  /// [adminKey] - Wallet admin key
  /// [serverUrl] - LNBits server URL
  /// [amountSats] - Amount to claim (within min/max range)
  /// 
  /// Returns claim result data
  Future<Map<String, dynamic>> claimVoucher({
    required Map<String, dynamic> voucherInfo,
    required String adminKey,
    required String serverUrl,
    required int amountSats,
  }) async {
    try {
      _debugLog('[INVOICE_SERVICE] Claiming LNURL-withdraw voucher');
      _debugLog('[INVOICE_SERVICE] Amount to claim: $amountSats sats');
      
      // Validate amount is within voucher limits
      final minSats = voucherInfo['minSats'] as int;
      final maxSats = voucherInfo['maxSats'] as int;
      
      if (amountSats < minSats || amountSats > maxSats) {
        throw Exception('Cantidad inválida. Debe estar entre $minSats y $maxSats sats');
      }
      
      final callback = voucherInfo['callback'] as String;
      final k1 = voucherInfo['k1'] as String;
      final description = voucherInfo['description'] as String;
      
      // Step 1: Create an invoice for the requested amount
      final invoice = await createInvoice(
        serverUrl: serverUrl,
        adminKey: adminKey,
        amount: amountSats,
        memo: description,
      );
      
      _debugLog('[INVOICE_SERVICE] Created invoice for $amountSats sats');
      _debugLog('[INVOICE_SERVICE] Invoice: ${invoice.paymentRequest.substring(0, 20)}...');
      
      // Step 2: Send the invoice to the callback to claim the voucher
      final claimResponse = await _dio.get(
        callback,
        queryParameters: {
          'k1': k1,
          'pr': invoice.paymentRequest,
        },
      );
      
      if (claimResponse.statusCode != 200) {
        throw Exception('Error reclamando voucher (${claimResponse.statusCode})');
      }
      
      final claimResult = claimResponse.data as Map<String, dynamic>;
      _debugLog('[INVOICE_SERVICE] Claim result: $claimResult');
      
      // Step 3: Check if the claim was successful
      if (claimResult['status'] == 'OK') {
        _debugLog('[INVOICE_SERVICE] ✅ Voucher claimed successfully');
        
        return {
          'success': true,
          'amount': amountSats,
          'description': description,
          'invoice_hash': invoice.paymentHash,
          'invoice': invoice.paymentRequest,
        };
      } else {
        final reason = claimResult['reason'] ?? 'Error desconocido';
        throw Exception('Error del servidor: $reason');
      }
      
    } catch (e) {
      _debugLog('[INVOICE_SERVICE] Error reclamando voucher: $e');
      
      // Analyze the error and throw a specific exception type
      final errorAnalysis = _analyzeVoucherError(e);
      throw VoucherException(errorAnalysis['type']!, errorAnalysis['technical']!);
    }
  }

  /// Analyzes the error response and returns a specific error type and message
  /// This helps provide user-friendly error messages for different voucher errors
  Map<String, String> _analyzeVoucherError(dynamic error) {
    String errorType = 'generic';
    String technicalMessage = error.toString().toLowerCase();
    
    // Check for DioException with response data
    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      final responseData = error.response?.data?.toString()?.toLowerCase() ?? '';
      
      // Log the original response object so `redactForLog` can mask sensitive
      // keys. `responseData` is only for classification.
      _debugLog('[INVOICE_SERVICE] Analyzing error - Status: $statusCode, Data: ${redactForLog(error.response?.data)}');
      
      // Analyze by status code first
      switch (statusCode) {
        case 400:
          if (responseData.contains('already') || responseData.contains('used') || responseData.contains('claimed')) {
            errorType = 'already_claimed';
          } else if (responseData.contains('invalid') || responseData.contains('malformed')) {
            errorType = 'invalid_code';
          } else if (responseData.contains('amount')) {
            errorType = 'invalid_amount';
          } else {
            errorType = 'invalid_code';
          }
          break;
          
        case 404:
          if (responseData.contains('expired') || responseData.contains('expire')) {
            errorType = 'expired';
          } else {
            errorType = 'not_found';
          }
          break;
          
        case 429:
          errorType = 'server_error'; // Rate limited
          break;
          
        case 500:
        case 502:
        case 503:
          errorType = 'server_error';
          break;
          
        default:
          if (error.type == DioExceptionType.connectionTimeout || 
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.connectionError) {
            errorType = 'connection_error';
          } else {
            errorType = 'generic';
          }
      }
      
      // Additional content-based analysis
      if (responseData.contains('insufficient') || responseData.contains('not enough')) {
        errorType = 'insufficient_funds';
      } else if (responseData.contains('expired') || responseData.contains('expire')) {
        errorType = 'expired';
      } else if (responseData.contains('already') || responseData.contains('used') || responseData.contains('claimed')) {
        errorType = 'already_claimed';
      } else if (responseData.contains('tag') && responseData.contains('null')) {
        errorType = 'invalid_code';
      }
    } else if (error is ApiError) {
      // Invoice creation now surfaces a typed `ApiError` instead of the raw
      // DioException, so classify it here before falling back to text.
      _debugLog(
        '[INVOICE_SERVICE] Analyzing ApiError - Status: ${error.statusCode}, '
        'Kind: ${error.kind.name}',
      );
      final detail = (error.detail ?? '').toLowerCase();
      switch (error.kind) {
        case ApiErrorKind.rateLimited:
        case ApiErrorKind.serverError:
          errorType = 'server_error';
        case ApiErrorKind.network:
          errorType = 'connection_error';
        case ApiErrorKind.validation:
          errorType = 'invalid_code';
        default:
          if ((error.statusCode ?? 0) >= 500) {
            errorType = 'server_error';
          }
      }
      if (detail.contains('insufficient') || detail.contains('not enough')) {
        errorType = 'insufficient_funds';
      } else if (detail.contains('expired') || detail.contains('expire')) {
        errorType = 'expired';
      } else if (detail.contains('already') ||
          detail.contains('used') ||
          detail.contains('claimed')) {
        errorType = 'already_claimed';
      } else if (detail.contains('not found')) {
        errorType = 'not_found';
      }
    } else {
      if (technicalMessage.contains('already') || technicalMessage.contains('used') || technicalMessage.contains('claimed')) {
        errorType = 'already_claimed';
      } else if (technicalMessage.contains('expired') || technicalMessage.contains('expire')) {
        errorType = 'expired';
      } else if (technicalMessage.contains('not found') || technicalMessage.contains('404')) {
        errorType = 'not_found';
      } else if (technicalMessage.contains('connection') || technicalMessage.contains('network')) {
        errorType = 'connection_error';
      } else if (technicalMessage.contains('server') || technicalMessage.contains('500')) {
        errorType = 'server_error';
      } else if (technicalMessage.contains('invalid') || technicalMessage.contains('tag') || technicalMessage.contains('null')) {
        errorType = 'invalid_code';
      }
    }
    
    return {
      'type': errorType,
      'technical': error.toString(),
    };
  }

  void dispose() {
    _dio.close();
  }
}

/// Custom exception for voucher-related errors with specific error types
class VoucherException implements Exception {
  final String type;
  final String technicalMessage;

  const VoucherException(this.type, this.technicalMessage);

  @override
  String toString() => 'VoucherException: $type - $technicalMessage';
}