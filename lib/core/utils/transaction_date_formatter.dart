import 'package:flutter/widgets.dart';

import '../../l10n/generated/app_localizations.dart';

/// Formats a transaction timestamp as a relative, localized label.
///
/// Uses local calendar days (not 24-hour blocks) so a transaction from 23:30
/// seen at 00:30 is "Yesterday", not "Today". Today/Yesterday include the
/// local time (HH:mm); transactions from 2 to 6 calendar days ago use a
/// localized "N days ago" plural, and older ones fall back to a numeric date.
String formatTransactionDate(
  BuildContext context,
  DateTime timestamp, {
  DateTime? now,
}) {
  final l10n = AppLocalizations.of(context);
  final localNow = (now ?? DateTime.now()).toLocal();
  final localTs = timestamp.toLocal();

  // Compare calendar days via UTC dates to avoid DST 23/25-hour shifts.
  final todayDay = DateTime.utc(localNow.year, localNow.month, localNow.day);
  final txDay = DateTime.utc(localTs.year, localTs.month, localTs.day);
  final dayDiff = todayDay.difference(txDay).inDays;

  final time = '${localTs.hour.toString().padLeft(2, '0')}:'
      '${localTs.minute.toString().padLeft(2, '0')}';

  if (dayDiff == 0) {
    return l10n.transaction_date_today(time);
  }
  if (dayDiff == 1) {
    return l10n.transaction_date_yesterday(time);
  }
  if (dayDiff > 1 && dayDiff < 7) {
    return l10n.transaction_date_days_ago(dayDiff);
  }
  return '${localTs.day}/${localTs.month}/${localTs.year}';
}
