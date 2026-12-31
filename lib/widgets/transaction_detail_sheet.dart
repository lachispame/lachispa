import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/utils/sats_formatter.dart';
import '../core/utils/transaction_day_grouper.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/transaction_info.dart';
import '../theme/app_tokens.dart';

/// Icon that represents a transaction taking its status and direction into
/// account. Shared by the history list, the recent activity preview and the
/// detail sheet.
IconData transactionIconFor(TransactionInfo transaction) {
  if (transaction.isPending) {
    return Icons.access_time;
  }
  if (transaction.isFailed) {
    return Icons.error_outline;
  }
  if (transaction.isIncoming) {
    return Icons.arrow_downward_rounded;
  }
  return Icons.arrow_upward_rounded;
}

/// Color that represents a transaction taking its status and direction into
/// account.
Color transactionColorFor(TransactionInfo transaction, AppTokens tokens) {
  if (transaction.isPending) {
    return tokens.statusWarning;
  }
  if (transaction.isFailed) {
    return tokens.statusUnhealthy;
  }
  if (transaction.isIncoming) {
    return tokens.statusHealthy;
  }
  return tokens.statusUnhealthy;
}

/// Direction/status label shown in list rows (Received/Sent/Pending/Failed).
String transactionStatusLabel(
  BuildContext context,
  TransactionInfo transaction,
) {
  final l10n = AppLocalizations.of(context);
  if (transaction.isPending) {
    return l10n.pending_label;
  }
  if (transaction.isFailed) {
    return l10n.failed_label;
  }
  return transaction.isIncoming ? l10n.received_label : l10n.sent_label;
}

/// Invoice status shown in the detail sheet (Valid/Pending/Failed).
String transactionStatusValue(
  BuildContext context,
  TransactionInfo transaction,
) {
  final l10n = AppLocalizations.of(context);
  if (transaction.isPending) {
    return l10n.pending_label;
  }
  if (transaction.isFailed) {
    return l10n.failed_label;
  }
  return l10n.valid_status;
}

/// Localized day and local time of a transaction, e.g. `Ayer 23:30` or
/// `10 dic 2026 12:00`. Shared by the recent activity preview and the detail
/// sheet so both always show the exact time.
String transactionDateTimeLabel(BuildContext context, DateTime timestamp) {
  final l10n = AppLocalizations.of(context);
  return formatTransactionDateTime(
    timestamp: timestamp,
    now: DateTime.now(),
    todayLabel: l10n.history_today_header,
    yesterdayLabel: l10n.history_yesterday_header,
    locale: Localizations.localeOf(context).toLanguageTag(),
  );
}

/// Fiat currencies needed to show "Then"/"Now" for [transactions]: the
/// currency each payment was created in, or the wallet's when unknown.
Set<String> transactionFiatCurrencies(Iterable<TransactionInfo> transactions) {
  final currencies = <String>{};
  for (final tx in transactions) {
    final currency = tx.originalFiatCurrency ?? tx.fiatCurrency;
    if (currency != null) currencies.add(currency);
  }
  return currencies;
}

/// Value of [transaction] today in [currency], given [ratesPerBtc] (fiat per
/// BTC). Null while the rate for that currency is not available.
double? currentFiatValueOf(
  TransactionInfo transaction,
  String currency,
  Map<String, double> ratesPerBtc,
) {
  final fiatPerBtc = ratesPerBtc[currency];
  if (fiatPerBtc == null) return null;
  return transaction.amountSats.abs() / 100000000.0 * fiatPerBtc;
}

/// Opens the shared transaction detail bottom sheet.
///
/// When [currentFiatValue] is given, the fiat value is shown as "Then" (value
/// at payment time) and "Now" (the same sats at the current rate, in the same
/// currency). It returns null while the current rate is not available.
Future<void> showTransactionDetailsSheet(
  BuildContext context,
  TransactionInfo transaction, {
  double? Function(TransactionInfo transaction, String currency)?
      currentFiatValue,
  VoidCallback? onHidePending,
}) {
  final t = context.tokens;
  final canHidePending = onHidePending != null &&
      transaction.isPending &&
      transaction.paymentHash != null;
  final iconColor = transactionColorFor(transaction, t);
  final hasOriginalFiat = transaction.originalFiatAmount != null &&
      transaction.originalFiatCurrency != null;
  final hasWalletFiat =
      transaction.fiatAmount != null && transaction.fiatCurrency != null;
  // Prefer the currency the payment was created in; fall back to the wallet's.
  final double? thenAmount = hasOriginalFiat
      ? transaction.originalFiatAmount
      : (hasWalletFiat ? transaction.fiatAmount : null);
  final String? thenCurrency = hasOriginalFiat
      ? transaction.originalFiatCurrency
      : (hasWalletFiat ? transaction.fiatCurrency : null);
  final showThenNow =
      currentFiatValue != null && thenAmount != null && thenCurrency != null;
  final thenText = showThenNow
      ? '${thenAmount.toStringAsFixed(2)} $thenCurrency'
      : '';
  final nowText = showThenNow
      ? '${currentFiatValue(transaction, thenCurrency)?.toStringAsFixed(2) ?? '...'} $thenCurrency'
      : '';
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      minChildSize: 0.5,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: t.dialogBackground,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: SingleChildScrollView(
          controller: scrollController,
          child: Padding(
            // The sheet draws under the system navigation bar; keep the last
            // rows clear of it.
            padding: EdgeInsets.fromLTRB(
              24,
              24,
              24,
              24 + MediaQuery.of(context).viewPadding.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        transactionIconFor(transaction),
                        color: iconColor,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            transactionStatusLabel(context, transaction),
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                SatsFormatter.formatSignedWithUnit(
                                  transaction.amountSats,
                                  isIncoming: transaction.type == TransactionType.incoming,
                                ),
                                style: TextStyle(
                                  color: iconColor,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              if (showThenNow) ...[
                                Text(
                                  '${AppLocalizations.of(context).history_then_label}: $thenText',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w400,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                Text(
                                  '${AppLocalizations.of(context).history_now_label}: $nowText',
                                  style: TextStyle(
                                    color: iconColor.withValues(alpha: 0.8),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ] else ...[
                              if (transaction.fiatAmount != null &&
                                  transaction.fiatCurrency != null)
                                Text(
                                  '${transaction.type == TransactionType.incoming ? '+' : '-'}${transaction.fiatAmount!.toStringAsFixed(2)} ${transaction.fiatCurrency}',
                                  style: TextStyle(
                                    color: iconColor.withValues(alpha: 0.8),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              if (transaction.originalFiatAmount != null &&
                                  transaction.originalFiatCurrency != null)
                                Text(
                                  '${transaction.originalFiatAmount!.toStringAsFixed(2)} ${transaction.originalFiatCurrency}',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w400,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (transaction.invoice != null &&
                    transaction.invoice!.isNotEmpty) ...[
                  _buildInvoiceQRSection(context, transaction, t),
                  const SizedBox(height: 24),
                ],
                _buildDetailRow(
                  context,
                  t,
                  AppLocalizations.of(context).transaction_detail_date,
                  transactionDateTimeLabel(context, transaction.timestamp),
                ),
                _buildDetailRow(
                  context,
                  t,
                  AppLocalizations.of(context).description_label,
                  transaction.displayMemo.isEmpty
                      ? AppLocalizations.of(context).no_description_text
                      : transaction.displayMemo,
                ),
                if (showThenNow) ...[
                  _buildDetailRow(
                    context,
                    t,
                    AppLocalizations.of(context).history_then_label,
                    thenText,
                  ),
                  _buildDetailRow(
                    context,
                    t,
                    AppLocalizations.of(context).history_now_label,
                    nowText,
                  ),
                  if (hasOriginalFiat && transaction.originalFiatRate != null)
                    _buildDetailRow(
                      context,
                      t,
                      AppLocalizations.of(context)
                          .transaction_detail_original_rate,
                      '${transaction.originalFiatRate!.toStringAsFixed(4)} sats/${transaction.originalFiatCurrency}',
                    )
                  else if (!hasOriginalFiat && transaction.fiatRate != null)
                    _buildDetailRow(
                      context,
                      t,
                      AppLocalizations.of(context)
                          .transaction_detail_wallet_rate,
                      '${transaction.fiatRate!.toStringAsFixed(2)} sats/${transaction.fiatCurrency}',
                    ),
                ] else ...[
                if (transaction.originalFiatAmount != null &&
                    transaction.originalFiatCurrency != null) ...[
                  _buildDetailRow(
                    context,
                    t,
                    AppLocalizations.of(context)
                        .transaction_detail_original_amount,
                    '${transaction.originalFiatAmount!.toStringAsFixed(2)} ${transaction.originalFiatCurrency}',
                  ),
                  if (transaction.originalFiatRate != null)
                    _buildDetailRow(
                      context,
                      t,
                      AppLocalizations.of(context)
                          .transaction_detail_original_rate,
                      '${transaction.originalFiatRate!.toStringAsFixed(4)} sats/${transaction.originalFiatCurrency}',
                    ),
                ],
                if (transaction.fiatAmount != null &&
                    transaction.fiatCurrency != null) ...[
                  _buildDetailRow(
                    context,
                    t,
                    AppLocalizations.of(context)
                        .transaction_detail_wallet_amount,
                    '${transaction.fiatAmount!.toStringAsFixed(2)} ${transaction.fiatCurrency}',
                  ),
                  if (transaction.fiatRate != null)
                    _buildDetailRow(
                      context,
                      t,
                      AppLocalizations.of(context)
                          .transaction_detail_wallet_rate,
                      '${transaction.fiatRate!.toStringAsFixed(2)} sats/${transaction.fiatCurrency}',
                    ),
                ],
                ],
                if (transaction.paymentHash != null)
                  _buildDetailRow(
                    context,
                    t,
                    AppLocalizations.of(context).payment_hash_label,
                    transaction.paymentHash!,
                    copyable: true,
                  ),
                if (transaction.fee != null)
                  _buildDetailRow(
                    context,
                    t,
                    AppLocalizations.of(context).transaction_detail_fee,
                    '${(transaction.fee! / 1000).toStringAsFixed(3)} sats',
                  ),
                _buildDetailRow(
                  context,
                  t,
                  AppLocalizations.of(context).invoice_status_label,
                  transactionStatusValue(context, transaction),
                ),
                if (canHidePending) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onHidePending();
                      },
                      icon: const Icon(Icons.visibility_off_outlined, size: 18),
                      label: Text(
                        AppLocalizations.of(context).clear_pending_invoice,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.statusWarning.withValues(alpha: 0.2),
                        foregroundColor: t.statusWarning,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _buildInvoiceQRSection(
  BuildContext context,
  TransactionInfo transaction,
  AppTokens t,
) {
  final invoice = transaction.invoice!;
  final l = AppLocalizations.of(context);
  return Column(
    children: [
      Center(
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: t.outlineStrong),
          ),
          child: QrImageView(
            data: invoice,
            version: QrVersions.auto,
            // Cap at 300 on wide screens; shrink to fit narrow phones (sheet
            // padding 24*2 + container padding 8*2 = 64 logical pixels reserved).
            size: math.min(300.0, MediaQuery.of(context).size.width - 64),
            backgroundColor: Colors.white,
            errorCorrectionLevel: QrErrorCorrectLevel.H,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: Colors.black,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: Colors.black,
            ),
            embeddedImage: const AssetImage('Logo/chispalogoredondo.png'),
            embeddedImageStyle: const QrEmbeddedImageStyle(
              size: Size(60, 60),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => _copyInvoice(context, invoice),
          icon: Icon(Icons.copy, size: 18, color: t.textPrimary),
          label: Text(
            l.copy_invoice_button,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: t.outlineStrong, width: 1),
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    ],
  );
}

Future<void> _copyInvoice(BuildContext context, String invoice) async {
  await Clipboard.setData(ClipboardData(text: invoice));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(AppLocalizations.of(context).invoice_copied_message),
      duration: const Duration(seconds: 2),
    ),
  );
}

Future<void> _copyValue(BuildContext context, String value) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(AppLocalizations.of(context).address_copied_message),
    ),
  );
}

Widget _buildDetailRow(
  BuildContext context,
  AppTokens t,
  String label,
  String value, {
  bool copyable = false,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: TextStyle(
              color: t.textSecondary,
              fontSize: 14,
            ),
          ),
        ),
        Expanded(
          child: GestureDetector(
            onTap: copyable ? () => _copyValue(context, value) : null,
            child: Text(
              value,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                decoration: copyable ? TextDecoration.underline : null,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
