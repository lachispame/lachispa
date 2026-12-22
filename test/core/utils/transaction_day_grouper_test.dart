import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lachispa/core/utils/transaction_day_grouper.dart';
import 'package:lachispa/models/transaction_info.dart';

TransactionInfo _tx({
  required String id,
  required DateTime timestamp,
  TransactionType type = TransactionType.incoming,
}) {
  return TransactionInfo(
    id: id,
    walletId: 'w1',
    amount: type == TransactionType.incoming ? 100000 : -50000,
    memo: 'tx $id',
    timestamp: timestamp,
    type: type,
    status: TransactionStatus.completed,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('es');
  });

  group('transaction_day_grouper (#154)', () {
    test('returns empty lists for empty input', () {
      expect(groupTransactionsByDay(const []), isEmpty);
      expect(buildGroupedHistoryItems(const []), isEmpty);
    });

    test('groups transactions by local calendar day preserving order', () {
      final txs = [
        _tx(id: '1', timestamp: DateTime(2026, 12, 22, 18, 30)),
        _tx(id: '2', timestamp: DateTime(2026, 12, 22, 9, 15)),
        _tx(id: '3', timestamp: DateTime(2026, 12, 21, 23, 59)),
        _tx(id: '4', timestamp: DateTime(2026, 12, 10, 12, 0)),
      ];

      final groups = groupTransactionsByDay(txs);
      expect(groups.length, 3);
      expect(groups[0].localDay, DateTime(2026, 12, 22));
      expect(groups[0].transactions.map((t) => t.id), ['1', '2']);
      expect(groups[1].localDay, DateTime(2026, 12, 21));
      expect(groups[1].transactions.map((t) => t.id), ['3']);
      expect(groups[2].localDay, DateTime(2026, 12, 10));
      expect(groups[2].transactions.map((t) => t.id), ['4']);
    });

    test('filtering by type produces no empty day headers', () {
      final all = [
        _tx(
          id: 'today-in',
          timestamp: DateTime(2026, 12, 22, 10, 0),
          type: TransactionType.incoming,
        ),
        _tx(
          id: 'yesterday-out',
          timestamp: DateTime(2026, 12, 21, 10, 0),
          type: TransactionType.outgoing,
        ),
        _tx(
          id: 'older-in',
          timestamp: DateTime(2026, 12, 15, 10, 0),
          type: TransactionType.incoming,
        ),
      ];

      final incomingOnly =
          all.where((t) => t.type == TransactionType.incoming).toList();
      final items = buildGroupedHistoryItems(incomingOnly);

      final headers = items.whereType<HistoryDayHeaderItem>().toList();
      expect(headers.length, 2);
      expect(headers[0].localDay, DateTime(2026, 12, 22));
      expect(headers[0].isFirstGroup, isTrue);
      expect(headers[1].localDay, DateTime(2026, 12, 15));
      expect(headers[1].isFirstGroup, isFalse);

      final outgoingOnly =
          all.where((t) => t.type == TransactionType.outgoing).toList();
      final outHeaders =
          buildGroupedHistoryItems(outgoingOnly)
              .whereType<HistoryDayHeaderItem>()
              .toList();
      expect(outHeaders.length, 1);
      expect(outHeaders.single.localDay, DateTime(2026, 12, 21));
      expect(outHeaders.single.isFirstGroup, isTrue);
    });

    test('formats Today, Yesterday, and older localized dates', () {
      final now = DateTime(2026, 12, 22, 14, 0);

      expect(
        formatTransactionDayHeader(
          localDay: DateTime(2026, 12, 22),
          now: now,
          todayLabel: 'Today',
          yesterdayLabel: 'Yesterday',
          locale: 'en',
        ),
        'Today',
      );
      expect(
        formatTransactionDayHeader(
          localDay: DateTime(2026, 12, 21),
          now: now,
          todayLabel: 'Today',
          yesterdayLabel: 'Yesterday',
          locale: 'en',
        ),
        'Yesterday',
      );
      expect(
        formatTransactionDayHeader(
          localDay: DateTime(2026, 12, 10),
          now: now,
          todayLabel: 'Today',
          yesterdayLabel: 'Yesterday',
          locale: 'en',
        ),
        'Dec 10, 2026',
      );
      expect(
        formatTransactionDayHeader(
          localDay: DateTime(2026, 12, 22),
          now: now,
          todayLabel: 'Hoy',
          yesterdayLabel: 'Ayer',
          locale: 'es',
        ),
        'Hoy',
      );
    });
  });
}
