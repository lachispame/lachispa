import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, kIsWeb, TargetPlatform;

import '../../services/app_info_service.dart';
import '../utils/proxy_config.dart';
import 'api_error.dart';
import 'redaction.dart';

/// Single Dio configuration for LNbits and other HTTP services.
///
/// Logging is safe by construction: headers and bodies are never printed and
/// error lines pass through [redactText].
class ApiClient {
  final Dio dio;

  ApiClient({
    Duration connectTimeout = const Duration(seconds: 15),
    Duration? receiveTimeout,
    Duration? sendTimeout,
    bool androidRequestHeaders = false,
    String? userAgentPlatform,
    bool followRedirects = true,
    bool acceptRedirectsAsSuccess = false,
    bool proxyLogging = false,
  }) : dio = Dio() {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    dio.options.headers['Content-Type'] = 'application/json';
    dio.options.headers['User-Agent'] =
        AppInfoService.getUserAgent(userAgentPlatform);

    dio.options.connectTimeout = connectTimeout;
    dio.options.receiveTimeout = receiveTimeout ?? connectTimeout;
    dio.options.sendTimeout = sendTimeout ?? connectTimeout;

    if (androidRequestHeaders) {
      dio.options.headers['Accept'] = 'application/json';
      dio.options.headers['Cache-Control'] = 'no-cache';
      dio.options.headers.remove('Accept-Encoding');
      dio.options.headers.remove('Connection');
      dio.options.headers.remove('DNT');
      dio.options.headers.remove('Upgrade-Insecure-Requests');
    }

    dio.options.followRedirects = followRedirects;
    if (isAndroid) dio.options.maxRedirects = 3;

    if (acceptRedirectsAsSuccess) {
      dio.options.validateStatus = (status) =>
          status != null && status >= 200 && status < 400;
    }

    ProxyConfig.configureProxy(dio, enableLogging: proxyLogging);

    dio.interceptors.add(
      LogInterceptor(
        requestBody: false,
        responseBody: false,
        requestHeader: false,
        responseHeader: false,
        error: true,
        logPrint: (obj) => _log('${redactText(obj.toString())}'),
      ),
    );
  }

  /// Runs [request] and translates any [DioException] into an [ApiError].
  Future<Response<T>> apiCall<T>(
    Future<Response<T>> Function(Dio dio) request, {
    String? endpoint,
    bool keyAuthenticated = false,
  }) async {
    try {
      return await request(dio);
    } on DioException catch (error) {
      throw ApiError.fromDio(
        error,
        endpoint: endpoint,
        keyAuthenticated: keyAuthenticated,
      );
    }
  }

  /// Runs [request] and decodes the response body with [decode].
  Future<R> apiCallDecoded<R, T>(
    Future<Response<T>> Function(Dio dio) request, {
    String? endpoint,
    bool keyAuthenticated = false,
    required R Function(T? data) decode,
  }) async {
    final response = await apiCall(
      request,
      endpoint: endpoint,
      keyAuthenticated: keyAuthenticated,
    );
    return decode(response.data);
  }

  static void _log(String message) {
    // Only compile debug diagnostics in debug builds; release stays silent.
    if (kDebugMode) {
      // ignore: avoid_print
      print('[API_CLIENT] $message');
    }
  }
}
