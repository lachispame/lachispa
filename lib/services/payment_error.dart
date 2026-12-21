import 'package:dio/dio.dart';

import '../core/api/api_error.dart';

enum PaymentErrorKind {
  insufficientBalance,
  feeReserveRequired,
  alreadyPaid,
  stillPending,
  routeNotFound,
  paymentNotFound,
  authenticationError,
  amountlessInvoice,
  lnurlOrDecodeError,
  serverError,
  networkError,
  timeout,
  unknown,
}

class PaymentError implements Exception {
  final PaymentErrorKind kind;
  final String? rawDetail;
  final int? statusCode;

  const PaymentError(this.kind, {this.rawDetail, this.statusCode});

  static PaymentError fromDio(DioException e) {
    final status = e.response?.statusCode;
    final detail = _extractDetail(e.response?.data);

    // 1) Classify by body text first — LNbits errors carry the same strings
    //    regardless of whether the status is wrapped by a proxy (e.g. 520).
    if (detail != null) {
      final lower = detail.toLowerCase();
      if (lower.contains('insufficient balance') ||
          lower.contains('not enough funds')) {
        return PaymentError(PaymentErrorKind.insufficientBalance,
            rawDetail: detail, statusCode: status);
      }
      if (lower.contains('must reserve at least')) {
        return PaymentError(PaymentErrorKind.feeReserveRequired,
            rawDetail: detail, statusCode: status);
      }
      if (lower.contains('already paid')) {
        return PaymentError(PaymentErrorKind.alreadyPaid,
            rawDetail: detail, statusCode: status);
      }
      if (lower.contains('still pending')) {
        return PaymentError(PaymentErrorKind.stillPending,
            rawDetail: detail, statusCode: status);
      }
      if (lower.contains('failed node') ||
          lower.contains('retrying is not possible') ||
          lower.contains('no_route') ||
          lower.contains('no route')) {
        return PaymentError(PaymentErrorKind.routeNotFound,
            rawDetail: detail, statusCode: status);
      }
      if (lower.contains('amountless')) {
        return PaymentError(PaymentErrorKind.amountlessInvoice,
            rawDetail: detail, statusCode: status);
      }
    }

    // 2) Fall back to status-code classification.
    if (status == 401) {
      return PaymentError(PaymentErrorKind.authenticationError,
          rawDetail: detail, statusCode: status);
    }
    if (status == 404) {
      return PaymentError(PaymentErrorKind.paymentNotFound,
          rawDetail: detail, statusCode: status);
    }
    if (status == 520 || status == 500 || status == 502 || status == 503) {
      return PaymentError(PaymentErrorKind.serverError,
          rawDetail: detail, statusCode: status);
    }
    if (status == 400) {
      return PaymentError(PaymentErrorKind.lnurlOrDecodeError,
          rawDetail: detail, statusCode: status);
    }
    if (status == null) {
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return PaymentError(PaymentErrorKind.timeout,
              rawDetail: detail, statusCode: status);
        case DioExceptionType.connectionError:
        case DioExceptionType.badCertificate:
          return PaymentError(PaymentErrorKind.networkError,
              rawDetail: detail, statusCode: status);
        case DioExceptionType.badResponse:
        case DioExceptionType.cancel:
        case DioExceptionType.unknown:
          break;
      }
    }
    return PaymentError(PaymentErrorKind.unknown,
        rawDetail: detail, statusCode: status);
  }

  static String? _extractDetail(dynamic body) {
    return ApiError.extractDetail(body);
  }

  @override
  String toString() =>
      'PaymentError(${kind.name}, status=$statusCode, detail=$rawDetail)';
}
