import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/services/payment_error.dart';

DioException _dioError(
  DioExceptionType type, {
  int? statusCode,
  Object? data,
}) {
  final options = RequestOptions(path: '/api/v1/payments');
  return DioException(
    requestOptions: options,
    type: type,
    response: statusCode == null
        ? null
        : Response(
            requestOptions: options,
            statusCode: statusCode,
            data: data,
          ),
  );
}

void main() {
  group('PaymentError.fromDio', () {
    test('classifies connectionError without response as networkError', () {
      final err = PaymentError.fromDio(
        _dioError(DioExceptionType.connectionError),
      );
      expect(err.kind, PaymentErrorKind.networkError);
      expect(err.statusCode, isNull);
    });

    test('classifies badCertificate without response as networkError', () {
      final err = PaymentError.fromDio(
        _dioError(DioExceptionType.badCertificate),
      );
      expect(err.kind, PaymentErrorKind.networkError);
      expect(err.statusCode, isNull);
    });

    test('classifies connection/send/receive timeouts as timeout', () {
      for (final type in const [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        final err = PaymentError.fromDio(_dioError(type));
        expect(err.kind, PaymentErrorKind.timeout, reason: 'Failed for $type');
        expect(err.statusCode, isNull);
      }
    });

    test('keeps cancel and unknown without response as unknown', () {
      for (final type in const [
        DioExceptionType.cancel,
        DioExceptionType.unknown,
      ]) {
        final err = PaymentError.fromDio(_dioError(type));
        expect(err.kind, PaymentErrorKind.unknown, reason: 'Failed for $type');
      }
    });

    test('preserves body-based classification when server responds', () {
      final err = PaymentError.fromDio(
        _dioError(
          DioExceptionType.badResponse,
          statusCode: 520,
          data: {'detail': 'Invoice already paid'},
        ),
      );
      expect(err.kind, PaymentErrorKind.alreadyPaid);
      expect(err.statusCode, 520);
    });
  });
}
