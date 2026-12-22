import 'package:flutter/widgets.dart';

import '../../l10n/generated/app_localizations.dart';

/// Formats a transaction timestamp as a relative, localized label.
///
/// Today/Yesterday include the local time (HH:mm); transactions from 2 to 6
/// days ago use a localized "N days ago" plural, and older ones fall back to
/// a numeric date.
String formatTransactionDate(BuildContext context, DateTime timestamp) {
  final l10n = AppLocalizations.of(context);
  final now = DateTime.now();
  final difference = now.difference(timestamp);

  final time = '${timestamp.hour.toString().padLeft(2, '0')}:'
      '${timestamp.minute.toString().padLeft(2, '0')}';

  if (!difference.isNegative && difference.inDays == 0) {
    return l10n.transaction_date_today(time);
  }
  if (difference.inDays == 1) {
    return l10n.transaction_date_yesterday(time);
  }
  if (difference.inDays > 1 && difference.inDays < 7) {
    return l10n.transaction_date_days_ago(difference.inDays);
  }
  return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
}
