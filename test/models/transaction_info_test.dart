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
  group('TransactionInfo.formattedDateAt', () {
    test('formats Today using the local calendar day and local time', () {
      final now = DateTime(2026, 6, 15, 12, 0);
      final local = DateTime(2026, 6, 15, 0, 5);

      expect(_tx(local.toUtc()).formattedDateAt(now), 'Today 00:05');
    });

    test('formats Yesterday by local calendar day across midnight', () {
      final now = DateTime(2026, 6, 15, 0, 5);
      final local = DateTime(2026, 6, 14, 23, 30);

      expect(_tx(local.toUtc()).formattedDateAt(now), 'Yesterday 23:30');
    });

    test('formats Yesterday across a DST spring-forward transition', () {
      final now = DateTime(2026, 3, 9, 12, 0);
      final local = DateTime(2026, 3, 8, 0, 5);

      expect(_tx(local.toUtc()).formattedDateAt(now), 'Yesterday 00:05');
    });

    test('formats older dates using local date fields', () {
      final now = DateTime(2026, 6, 15, 12, 0);
      final local = DateTime(2025, 1, 15, 12, 0);

      expect(_tx(local.toUtc()).formattedDateAt(now), '15/1/2025');
    });
  });
}
