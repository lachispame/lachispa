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

    test('groups UTC timestamps by their local calendar day', () {
      final instants = [
        DateTime.utc(2026, 12, 22, 0, 30),
        DateTime.utc(2026, 12, 22, 23, 30),
      ];

      for (final instant in instants) {
        final local = instant.toLocal();
        final groups = groupTransactionsByDay([
          _tx(id: 'utc', timestamp: instant),
        ]);

        expect(
          groups.single.localDay,
          DateTime(local.year, local.month, local.day),
        );
        if (local.day != instant.day) {
          expect(
            groups.single.localDay,
            isNot(DateTime(instant.year, instant.month, instant.day)),
          );
        }
      }
    });

    test('handles year and month boundaries for Yesterday', () {
      expect(
        formatTransactionDayHeader(
          localDay: DateTime(2026, 12, 31),
          now: DateTime(2027, 1, 1),
          todayLabel: 'Today',
          yesterdayLabel: 'Yesterday',
          locale: 'en',
        ),
        'Yesterday',
      );
      expect(
        formatTransactionDayHeader(
          localDay: DateTime(2026, 11, 30),
          now: DateTime(2026, 12, 1),
          todayLabel: 'Today',
          yesterdayLabel: 'Yesterday',
          locale: 'en',
        ),
        'Yesterday',
      );
    });

    test('formats an older date in Spanish', () {
      expect(
        formatTransactionDayHeader(
          localDay: DateTime(2026, 12, 10),
          now: DateTime(2026, 12, 22),
          todayLabel: 'Hoy',
          yesterdayLabel: 'Ayer',
          locale: 'es',
        ),
        '10 dic 2026',
      );
    });

    test('falls back to a formatted date for an invalid locale', () {
      final result = formatTransactionDayHeader(
        localDay: DateTime(2026, 12, 10),
        now: DateTime(2026, 12, 22),
        todayLabel: 'Today',
        yesterdayLabel: 'Yesterday',
        locale: 'xx-invalid',
      );

      expect(result, isNotEmpty);
      expect(result, contains('2026'));
      expect(result, isNot(anyOf('Today', 'Yesterday')));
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

    test('formats the card time in local time', () {
      final local = DateTime(2026, 6, 15, 0, 5);

      expect(
        formatTransactionTime(timestamp: local.toUtc(), locale: 'en'),
        '00:05',
      );
      // Spanish uses `H:mm`, without a leading zero.
      expect(
        formatTransactionTime(timestamp: local.toUtc(), locale: 'es'),
        '0:05',
      );
    });

    test('falls back to a formatted time for an invalid locale', () {
      expect(
        formatTransactionTime(
          timestamp: DateTime(2026, 6, 15, 18, 30),
          locale: 'xx-invalid',
        ),
        '18:30',
      );
    });

    test('formats the details date as Today plus local time', () {
      final local = DateTime(2026, 6, 15, 0, 5);

      expect(
        formatTransactionDateTime(
          timestamp: local.toUtc(),
          now: DateTime(2026, 6, 15, 12, 0),
          todayLabel: 'Hoy',
          yesterdayLabel: 'Ayer',
          locale: 'es',
        ),
        'Hoy 0:05',
      );
    });

    test('formats the details date as Yesterday across midnight', () {
      final local = DateTime(2026, 6, 14, 23, 30);

      expect(
        formatTransactionDateTime(
          timestamp: local.toUtc(),
          now: DateTime(2026, 6, 15, 0, 5),
          todayLabel: 'Hoy',
          yesterdayLabel: 'Ayer',
          locale: 'es',
        ),
        'Ayer 23:30',
      );
    });

    // Only meaningful in a timezone that observes this transition: CI runs it
    // with TZ=America/New_York, where 8 March 2026 is a 23-hour day.
    test('formats the details date as Yesterday across a DST transition', () {
      final local = DateTime(2026, 3, 8, 0, 5);

      expect(
        formatTransactionDateTime(
          timestamp: local.toUtc(),
          now: DateTime(2026, 3, 9, 12, 0),
          todayLabel: 'Today',
          yesterdayLabel: 'Yesterday',
          locale: 'en',
        ),
        'Yesterday 00:05',
      );
    });

    test('formats an older details date with the localized date and time', () {
      final local = DateTime(2025, 1, 15, 12, 0);

      expect(
        formatTransactionDateTime(
          timestamp: local.toUtc(),
          now: DateTime(2026, 6, 15, 12, 0),
          todayLabel: 'Hoy',
          yesterdayLabel: 'Ayer',
          locale: 'es',
        ),
        '15 ene 2025 12:00',
      );
    });
  });
}
