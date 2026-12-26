import 'dart:async';

import '../models/wallet_info.dart';
import '../providers/wallet_provider.dart';
import '../services/invoice_service.dart';
import 'payment_result_screen.dart';

/// Builds the status check the payment result screen runs while a payment is
/// pending, or `null` when the payment response carried no payment hash.
///
/// Uses the wallet's invoice key (the least-privileged key that can read a
/// payment) and refreshes the balance once the payment settles either way.
PaymentStatusPoller? buildPaymentStatusPoller({
  required InvoiceService invoiceService,
  required WalletProvider walletProvider,
  required String serverUrl,
  required WalletInfo wallet,
  required Object? paymentHash,
}) {
  final hash = paymentHash?.toString().trim() ?? '';
  if (hash.isEmpty) return null;

  final apiKey = wallet.inKey.isNotEmpty ? wallet.inKey : wallet.adminKey;

  return () async {
    final snapshot = await invoiceService.getPaymentStatus(
      serverUrl: serverUrl,
      apiKey: apiKey,
      paymentHash: hash,
    );
    final status = PaymentResultStatus.fromLnbits(snapshot.status);

    if (status != PaymentResultStatus.pending) {
      unawaited(
        walletProvider
            .refreshPrimaryBalance(serverUrl: serverUrl)
            .catchError((Object _) {}),
      );
    }

    return PaymentStatusUpdate(status, feeMsat: snapshot.feeMsat);
  };
}
