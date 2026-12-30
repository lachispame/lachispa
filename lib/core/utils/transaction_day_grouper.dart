import 'package:intl/intl.dart';
import '../../models/transaction_info.dart';

/// A calendar-day bucket of transactions in local time.
class TransactionDayGroup {
  final DateTime localDay;
  final List<TransactionInfo> transactions;

  const TransactionDayGroup({
    required this.localDay,
    required this.transactions,
  });
}

/// Flattened item for rendering grouped transactions lazily in a ListView.
sealed class HistoryListItem {
  const HistoryListItem();
}

class HistoryDayHeaderItem extends HistoryListItem {
  final DateTime localDay;
  final bool isFirstGroup;

  const HistoryDayHeaderItem({
    required this.localDay,
    required this.isFirstGroup,
  });
}

class HistoryTransactionItem extends HistoryListItem {
  final TransactionInfo transaction;

  const HistoryTransactionItem(this.transaction);
}

/// Groups [transactions] by local calendar day preserving their relative order.
/// Returns an empty list when [transactions] is empty (never emits empty groups).
List<TransactionDayGroup> groupTransactionsByDay(
  List<TransactionInfo> transactions,
) {
  if (transactions.isEmpty) return const [];

  final groups = <TransactionDayGroup>[];
  final byDay = <DateTime, List<TransactionInfo>>{};

  for (final tx in transactions) {
    final local = tx.timestamp.toLocal();
    final dayKey = DateTime(local.year, local.month, local.day);
    final bucket = byDay[dayKey];
    if (bucket != null) {
      bucket.add(tx);
    } else {
      final list = <TransactionInfo>[tx];
      byDay[dayKey] = list;
      groups.add(TransactionDayGroup(localDay: dayKey, transactions: list));
    }
  }

  return groups;
}

/// Flattens grouped transactions into alternating day headers and tx items.
List<HistoryListItem> buildGroupedHistoryItems(
  List<TransactionInfo> transactions,
) {
  final groups = groupTransactionsByDay(transactions);
  if (groups.isEmpty) return const [];

  final items = <HistoryListItem>[];
  for (var i = 0; i < groups.length; i++) {
    final group = groups[i];
    items.add(HistoryDayHeaderItem(localDay: group.localDay, isFirstGroup: i == 0));
    for (final tx in group.transactions) {
      items.add(HistoryTransactionItem(tx));
    }
  }
  return items;
}

/// Formats a local calendar day as [todayLabel], [yesterdayLabel], or a
/// locale-formatted date (`DateFormat.yMMMd(locale)`).
String formatTransactionDayHeader({
  required DateTime localDay,
  required DateTime now,
  required String todayLabel,
  required String yesterdayLabel,
  required String locale,
}) {
  final nowLocal = now.toLocal();
  final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  final day = DateTime(localDay.year, localDay.month, localDay.day);

  if (day == today) return todayLabel;
  if (day == yesterday) return yesterdayLabel;

  try {
    return DateFormat.yMMMd(locale).format(day);
  } catch (_) {
    return DateFormat.yMMMd().format(day);
  }
}

/// Formats the local time of [timestamp] as `HH:mm` for [locale], falling back
/// to the default locale when [locale] has no date symbols loaded.
String formatTransactionTime({
  required DateTime timestamp,
  required String locale,
}) {
  final local = timestamp.toLocal();
  try {
    return DateFormat.Hm(locale).format(local);
  } catch (_) {
    return DateFormat.Hm().format(local);
  }
}

/// Formats [timestamp] as its day header (see [formatTransactionDayHeader])
/// followed by its local time, e.g. `Ayer 23:30` or `10 dic 2026 12:00`.
String formatTransactionDateTime({
  required DateTime timestamp,
  required DateTime now,
  required String todayLabel,
  required String yesterdayLabel,
  required String locale,
}) {
  final local = timestamp.toLocal();
  final day = formatTransactionDayHeader(
    localDay: DateTime(local.year, local.month, local.day),
    now: now,
    todayLabel: todayLabel,
    yesterdayLabel: yesterdayLabel,
    locale: locale,
  );
  return '$day ${formatTransactionTime(timestamp: timestamp, locale: locale)}';
}
