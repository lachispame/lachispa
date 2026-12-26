import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_tokens.dart';

class InvoiceKeyScreen extends StatefulWidget {
  const InvoiceKeyScreen({super.key});

  @override
  State<InvoiceKeyScreen> createState() => _InvoiceKeyScreenState();
}

class _InvoiceKeyScreenState extends State<InvoiceKeyScreen> {
  bool _isKeyVisible = false;

  String _maskKey(String key) {
    if (key.length <= 8) return '•' * key.length;
    return '${key.substring(0, 4)}${'•' * (key.length - 8)}${key.substring(key.length - 4)}';
  }

  Future<void> _copyToClipboard(BuildContext context, String key) async {
    final l10n = AppLocalizations.of(context);
    final t = context.tokens;
    try {
      await Clipboard.setData(ClipboardData(text: key));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.invoice_key_copied),
          backgroundColor: t.statusHealthy,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.invoice_key_copy_failed),
          backgroundColor: t.statusUnhealthy,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: t.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(context, t),
              Expanded(
                child: _buildContent(context, t),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppTokens t) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.outline),
              ),
              child: Icon(
                Icons.arrow_back,
                color: t.textPrimary,
                size: 24,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              l10n.invoice_key_qr_title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: t.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, AppTokens t) {
    final l10n = AppLocalizations.of(context);
    return Consumer<WalletProvider>(
      builder: (context, walletProvider, child) {
        final wallet = walletProvider.primaryWallet;
        final invoiceKey = wallet?.inKey.trim() ?? '';

        if (wallet == null || invoiceKey.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: t.statusWarning,
                    size: 64,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.invoice_key_unavailable_title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: t.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.invoice_key_unavailable_subtitle,
                    style: TextStyle(
                      fontSize: 14,
                      color: t.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            children: [
              Text(
                l10n.invoice_key_qr_description,
                style: TextStyle(
                  fontSize: 14,
                  color: t.textSecondary,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              _buildQRCode(t, invoiceKey),
              const SizedBox(height: 24),
              _buildKeyInfo(context, t, invoiceKey),
              const SizedBox(height: 20),
              _buildCopyButton(context, t, invoiceKey),
              const SizedBox(height: 20),
              _buildWarning(context, t),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQRCode(AppTokens t, String invoiceKey) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.outline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: QrImageView(
        data: invoiceKey,
        version: QrVersions.auto,
        size: 220.0,
        backgroundColor: Colors.white,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Colors.black,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Colors.black,
        ),
        errorCorrectionLevel: QrErrorCorrectLevel.H,
      ),
    );
  }

  Widget _buildKeyInfo(BuildContext context, AppTokens t, String invoiceKey) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.invoice_key_label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: t.textSecondary,
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _isKeyVisible = !_isKeyVisible;
                  });
                },
                tooltip: _isKeyVisible
                    ? l10n.invoice_key_hide
                    : l10n.invoice_key_show,
                icon: Icon(
                  _isKeyVisible ? Icons.visibility_off : Icons.visibility,
                  color: t.textSecondary,
                  size: 20,
                ),
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _isKeyVisible ? invoiceKey : _maskKey(invoiceKey),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              color: t.textPrimary,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildCopyButton(
    BuildContext context,
    AppTokens t,
    String invoiceKey,
  ) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _copyToClipboard(context, invoiceKey),
        icon: const Icon(Icons.copy, size: 20),
        label: Text(
          l10n.copy_invoice_key,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: t.accentSolid,
          foregroundColor: t.accentForeground,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildWarning(BuildContext context, AppTokens t) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.statusWarningSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: t.statusWarning.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            color: t.statusWarning,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.invoice_key_security_warning,
              style: TextStyle(
                fontSize: 13,
                color: t.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
