import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/models/transaction_info.dart';

TransactionInfo _tx(DateTime timestamp) {
  return TransactionInfo(
    id: 'tx-1',
    walletId: 'w1',
    amount: 100000,
    memo: 'test',
    timestamp: timestamp,
    type: TransactionType.incoming,
    status: TransactionStatus.completed,
  );
}

void main() {
  group('TransactionInfo.formattedDate', () {
    test('formats Today using the local calendar day and local time', () {
      final now = DateTime.now();
      final local = DateTime(now.year, now.month, now.day, 0, 5);

      expect(_tx(local.toUtc()).formattedDate, 'Today 00:05');
    });

    test('formats Yesterday by local calendar day across midnight', () {
      final now = DateTime.now();
      final local = DateTime(now.year, now.month, now.day - 1, 23, 30);

      expect(_tx(local.toUtc()).formattedDate, 'Yesterday 23:30');
    });

    test('formats older dates using local date fields', () {
      final local = DateTime(2025, 1, 15, 12, 0);

      expect(_tx(local.toUtc()).formattedDate, '15/1/2025');
    });
  });
}
