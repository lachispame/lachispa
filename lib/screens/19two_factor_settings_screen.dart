import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_error_localization.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../theme/app_tokens.dart';

/// Manage TOTP two-factor authentication from an authenticated session:
/// inspect status, enable 2FA, regenerate recovery codes, and disable 2FA
/// when not enforced by the server.
class TwoFactorSettingsScreen extends StatefulWidget {
  const TwoFactorSettingsScreen({
    super.key,
    this.launchAuthenticatorUri,
  });

  /// Optional override for launching `otpauth://` URIs in tests.
  final Future<bool> Function(Uri uri)? launchAuthenticatorUri;

  @override
  State<TwoFactorSettingsScreen> createState() =>
      _TwoFactorSettingsScreenState();
}

class _TwoFactorSettingsScreenState extends State<TwoFactorSettingsScreen> {
  final _enrollFormKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  bool _isLoadingStatus = true;
  bool _isBusy = false;
  TwoFactorStatusResult? _statusResult;
  TwoFactorSetup? _activeSetup;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStatus();
    });
  }

  @override
  void dispose() {
    _activeSetup = null;
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    if (!mounted) return;
    setState(() => _isLoadingStatus = true);
    final result = await context.read<AuthProvider>().fetchTwoFactorStatus();
    if (!mounted) return;
    setState(() {
      _statusResult = result;
      _isLoadingStatus = false;
    });
  }

  Future<bool> _ensureFreshAuth({required bool requireTwoFactorCode}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _ReauthDialog(
        requireTwoFactorCode: requireTwoFactorCode,
      ),
    );
    return confirmed == true;
  }

  Future<void> _startEnableFlow(TwoFactorStatus status) async {
    if (_isBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final authProvider = context.read<AuthProvider>();

    if (status.verificationRequired) {
      final ok = await _ensureFreshAuth(requireTwoFactorCode: false);
      if (!mounted || !ok) return;
    }

    setState(() => _isBusy = true);
    late TwoFactorSetupResult result;
    try {
      result = await authProvider.startAuthenticatedTwoFactorSetup();
      if (!mounted) return;

      if (result.recentLoginRequired) {
        setState(() => _isBusy = false);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: false);
        if (!mounted || !ok) return;
        setState(() => _isBusy = true);
        result = await authProvider.startAuthenticatedTwoFactorSetup();
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }

    if (result.setup != null) {
      _codeController.clear();
      setState(() => _activeSetup = result.setup);
      return;
    }

    if (result.alreadyEnrolled) {
      _showSnackBar(l10n.two_factor_already_enrolled, isError: false);
      await _loadStatus();
      return;
    }

    if (result.disabled) {
      _showSnackBar(l10n.two_factor_status_unavailable, isError: true);
      await _loadStatus();
      return;
    }

    if (result.apiError != null) {
      _showSnackBar(
        result.apiError!.localizedMessageWithDetail(l10n),
        isError: true,
      );
      return;
    }

    _showSnackBar(l10n.two_factor_enrollment_error, isError: true);
  }

  Future<void> _confirmEnableFlow() async {
    if (_isBusy || _activeSetup == null) return;
    if (!_enrollFormKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context)!;
    final authProvider = context.read<AuthProvider>();
    final code = _codeController.text.trim();

    setState(() => _isBusy = true);
    late TwoFactorConfirmResult result;
    try {
      result = await authProvider.confirmAuthenticatedTwoFactor(code);
      if (!mounted) return;

      if (result.outcome == TwoFactorConfirmOutcome.recentLoginRequired ||
          result.outcome == TwoFactorConfirmOutcome.sessionExpired) {
        setState(() => _isBusy = false);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: false);
        if (!mounted || !ok) return;
        setState(() => _isBusy = true);
        result = await authProvider.confirmAuthenticatedTwoFactor(code);
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }

    switch (result.outcome) {
      case TwoFactorConfirmOutcome.success:
        // Wipe ephemeral TOTP secret and input immediately.
        setState(() => _activeSetup = null);
        _codeController.clear();
        if (result.recoveryCodes.isNotEmpty) {
          await _showAndAcknowledgeRecoveryCodes(result.recoveryCodes);
        }
        if (!mounted) return;
        _showSnackBar(l10n.two_factor_enabled_success, isError: false);
        await _loadStatus();
      case TwoFactorConfirmOutcome.invalidCode:
        _showSnackBar(l10n.two_factor_invalid_code, isError: true);
      case TwoFactorConfirmOutcome.recentLoginRequired:
      case TwoFactorConfirmOutcome.sessionExpired:
        _showSnackBar(l10n.two_factor_challenge_expired, isError: true);
      case TwoFactorConfirmOutcome.rateLimited:
        _showSnackBar(l10n.api_error_rate_limited, isError: true);
      case TwoFactorConfirmOutcome.noToken:
        _showSnackBar(l10n.login_error_no_token, isError: true);
      case TwoFactorConfirmOutcome.failed:
        _showSnackBar(
          result.apiError != null
              ? result.apiError!.localizedMessageWithDetail(l10n)
              : l10n.two_factor_enrollment_error,
          isError: true,
        );
    }
  }

  Future<void> _regenerateRecoveryFlow(TwoFactorStatus status) async {
    if (_isBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _showConfirmDialog(
      title: l10n.two_factor_regenerate_confirm_title,
      message: l10n.two_factor_regenerate_confirm_message,
      confirmLabel: l10n.two_factor_continue,
      destructive: false,
    );
    if (!mounted || !confirmed) return;

    final authProvider = context.read<AuthProvider>();
    if (status.verificationRequired) {
      final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
      if (!mounted || !ok) return;
    }

    setState(() => _isBusy = true);
    late TwoFactorRecoveryCodesResult result;
    try {
      result = await authProvider.regenerateTwoFactorRecoveryCodes();
      if (!mounted) return;

      if (result.outcome == TwoFactorRecoveryCodesOutcome.recentLoginRequired) {
        setState(() => _isBusy = false);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
        if (!mounted || !ok) return;
        setState(() => _isBusy = true);
        result = await authProvider.regenerateTwoFactorRecoveryCodes();
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }

    switch (result.outcome) {
      case TwoFactorRecoveryCodesOutcome.success:
        await _showAndAcknowledgeRecoveryCodes(result.recoveryCodes);
        if (!mounted) return;
        await _loadStatus();
      case TwoFactorRecoveryCodesOutcome.recentLoginRequired:
        _showSnackBar(l10n.two_factor_challenge_expired, isError: true);
      case TwoFactorRecoveryCodesOutcome.authRejected:
      case TwoFactorRecoveryCodesOutcome.failed:
        _showSnackBar(
          result.apiError != null
              ? result.apiError!.localizedMessageWithDetail(l10n)
              : l10n.api_error_unknown,
          isError: true,
        );
    }
  }

  Future<void> _disableFlow(TwoFactorStatus status) async {
    if (_isBusy || status.mandatory) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _showConfirmDialog(
      title: l10n.two_factor_disable_confirm_title,
      message: l10n.two_factor_disable_confirm_message,
      confirmLabel: l10n.two_factor_disable_button,
      destructive: true,
    );
    if (!mounted || !confirmed) return;

    final authProvider = context.read<AuthProvider>();
    if (status.verificationRequired) {
      final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
      if (!mounted || !ok) return;
    }

    setState(() => _isBusy = true);
    late TwoFactorDisableResult result;
    try {
      result = await authProvider.disableTwoFactor();
      if (!mounted) return;

      if (result.outcome == TwoFactorDisableOutcome.recentLoginRequired) {
        setState(() => _isBusy = false);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
        if (!mounted || !ok) return;
        setState(() => _isBusy = true);
        result = await authProvider.disableTwoFactor();
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }

    switch (result.outcome) {
      case TwoFactorDisableOutcome.success:
        _showSnackBar(l10n.two_factor_disabled_success, isError: false);
        await _loadStatus();
      case TwoFactorDisableOutcome.mandatory:
        _showSnackBar(l10n.two_factor_mandatory_notice, isError: true);
        await _loadStatus();
      case TwoFactorDisableOutcome.recentLoginRequired:
        _showSnackBar(l10n.two_factor_challenge_expired, isError: true);
      case TwoFactorDisableOutcome.noToken:
        _showSnackBar(l10n.login_error_no_token, isError: true);
      case TwoFactorDisableOutcome.authRejected:
      case TwoFactorDisableOutcome.failed:
        _showSnackBar(
          result.apiError != null
              ? result.apiError!.localizedMessageWithDetail(l10n)
              : l10n.api_error_unknown,
          isError: true,
        );
    }
  }

  Future<bool> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    required bool destructive,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final t = context.tokens;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.dialogBackground,
        title: Text(title, style: TextStyle(color: t.textPrimary)),
        content: Text(message, style: TextStyle(color: t.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              l10n.two_factor_cancel,
              style: TextStyle(color: t.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  destructive ? t.statusUnhealthy : t.accentSolid,
              foregroundColor:
                  destructive ? Colors.white : t.accentForeground,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _showAndAcknowledgeRecoveryCodes(List<String> codes) async {
    final l10n = AppLocalizations.of(context)!;
    final t = context.tokens;
    final authProvider = context.read<AuthProvider>();

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool isAcknowledging = false;
        String? ackError;
        bool authExpired = false;
        bool retriedAfterReauth = false;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> onContinue() async {
              if (isAcknowledging) return;
              if (authExpired) {
                Navigator.of(dialogContext).pop();
                return;
              }
              setDialogState(() {
                isAcknowledging = true;
                ackError = null;
              });
              var ackResult =
                  await authProvider.acknowledgeTwoFactorRecovery();
              if (!dialogContext.mounted) return;

              if (ackResult == RecoveryAckResult.authRejected &&
                  !retriedAfterReauth) {
                retriedAfterReauth = true;
                setDialogState(() => isAcknowledging = false);
                final refreshed = await _ensureFreshAuth(
                  requireTwoFactorCode: true,
                );
                if (!dialogContext.mounted) return;
                if (refreshed) {
                  setDialogState(() {
                    isAcknowledging = true;
                    ackError = null;
                  });
                  ackResult =
                      await authProvider.acknowledgeTwoFactorRecovery();
                  if (!dialogContext.mounted) return;
                }
              }

              switch (ackResult) {
                case RecoveryAckResult.ok:
                  Navigator.of(dialogContext).pop();
                case RecoveryAckResult.authRejected:
                  setDialogState(() {
                    isAcknowledging = false;
                    authExpired = true;
                    ackError = l10n.two_factor_recovery_ack_expired_notice;
                  });
                case RecoveryAckResult.failed:
                  setDialogState(() {
                    isAcknowledging = false;
                    ackError = l10n.two_factor_recovery_ack_error;
                  });
              }
            }

            return PopScope(
              canPop: false,
              child: AlertDialog(
                backgroundColor: t.dialogBackground,
                title: Text(
                  l10n.two_factor_recovery_title,
                  style: TextStyle(color: t.textPrimary),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.two_factor_recovery_instructions,
                        style: TextStyle(color: t.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.outline),
                        ),
                        child: SelectableText(
                          codes.join('\n'),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.textPrimary,
                          side: BorderSide(color: t.outline),
                        ),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: codes.join('\n')),
                          );
                          if (mounted) {
                            _showSnackBar(
                              l10n.two_factor_recovery_codes_copied,
                              isError: false,
                            );
                          }
                        },
                        icon: const Icon(Icons.copy, size: 18),
                        label: Text(l10n.two_factor_copy_recovery_codes),
                      ),
                      if (ackError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          ackError!,
                          style: TextStyle(
                            color: t.statusUnhealthy,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accentSolid,
                      foregroundColor: t.accentForeground,
                    ),
                    onPressed: isAcknowledging ? null : onContinue,
                    child: isAcknowledging
                        ? SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: t.accentForeground,
                            ),
                          )
                        : Text(
                            authExpired
                                ? l10n.two_factor_continue
                                : (ackError != null
                                    ? l10n.two_factor_retry
                                    : l10n.two_factor_continue),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openAuthenticatorApp(String rawUri) async {
    final l10n = AppLocalizations.of(context)!;
    final uri = Uri.tryParse(rawUri);
    if (uri == null) {
      _showSnackBar(l10n.two_factor_open_authenticator_error, isError: true);
      return;
    }

    try {
      final launched = widget.launchAuthenticatorUri != null
          ? await widget.launchAuthenticatorUri!(uri)
          : await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        _showSnackBar(
          l10n.two_factor_open_authenticator_error,
          isError: true,
        );
      }
    } catch (_) {
      if (mounted) {
        _showSnackBar(
          l10n.two_factor_open_authenticator_error,
          isError: true,
        );
      }
    }
  }

  void _cancelEnrollmentStep() {
    if (_isBusy) return;
    setState(() {
      _activeSetup = null;
      _codeController.clear();
    });
  }

  void _showSnackBar(String message, {required bool isError}) {
    if (!mounted) return;
    final t = context.tokens;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? t.statusUnhealthy : t.accentSolid,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.tokens;

    return PopScope(
      canPop: !_isBusy,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(gradient: t.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(t, l10n),
                Expanded(
                  child: _buildBody(t, l10n),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppTokens t, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: _isBusy
                ? null
                : () {
                    if (_activeSetup != null) {
                      _cancelEnrollmentStep();
                    } else {
                      Navigator.pop(context);
                    }
                  },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.outline, width: 1),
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
              _activeSetup != null
                  ? l10n.two_factor_enrollment_title
                  : l10n.two_factor_title,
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

  Widget _buildBody(AppTokens t, AppLocalizations l10n) {
    if (_activeSetup != null) {
      return _buildEnrollmentView(t, l10n, _activeSetup!);
    }

    if (_isLoadingStatus) {
      return Center(
        child: CircularProgressIndicator(color: t.accentSolid),
      );
    }

    final result = _statusResult;
    if (result == null) {
      return _buildErrorCard(t, l10n, l10n.two_factor_status_load_error);
    }

    switch (result.outcome) {
      case TwoFactorStatusOutcome.unsupported:
        return _buildUnavailableView(t, l10n);
      case TwoFactorStatusOutcome.authRejected:
      case TwoFactorStatusOutcome.failed:
        final message = result.apiError != null
            ? result.apiError!.localizedMessageWithDetail(l10n)
            : l10n.two_factor_status_load_error;
        return _buildErrorCard(t, l10n, message);
      case TwoFactorStatusOutcome.loaded:
        final status = result.status!;
        if (!status.available) {
          return _buildUnavailableView(t, l10n);
        }
        return _buildStatusView(t, l10n, status);
    }
  }

  Widget _buildUnavailableView(AppTokens t, AppLocalizations l10n) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.info_outline, color: t.textSecondary, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.two_factor_status_unavailable,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.two_factor_unavailable_description,
                style: TextStyle(fontSize: 14, color: t.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorCard(AppTokens t, AppLocalizations l10n, String message) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.statusUnhealthy),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                message,
                style: TextStyle(color: t.statusUnhealthy, fontSize: 14),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: t.accentSolid,
                  foregroundColor: t.accentForeground,
                ),
                onPressed: _loadStatus,
                child: Text(l10n.two_factor_retry),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusView(
    AppTokens t,
    AppLocalizations l10n,
    TwoFactorStatus status,
  ) {
    final badgeColor = status.enrolled ? t.statusHealthy : t.textSecondary;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      status.enrolled
                          ? Icons.verified_user
                          : Icons.shield_outlined,
                      color: badgeColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.two_factor_title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          status.enrolled
                              ? l10n.two_factor_status_enabled
                              : l10n.two_factor_status_disabled,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: badgeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                status.enrolled
                    ? l10n.two_factor_enabled_description
                    : l10n.two_factor_disabled_description,
                style: TextStyle(fontSize: 14, color: t.textSecondary),
              ),
              if (status.enrolled) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.two_factor_recovery_remaining(status.recoveryRemaining),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: t.textPrimary,
                  ),
                ),
                if (!status.recoverySaved) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.two_factor_recovery_not_saved_warning,
                    style: TextStyle(
                      fontSize: 13,
                      color: t.statusUnhealthy,
                    ),
                  ),
                ],
                if (status.mandatory) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.two_factor_mandatory_notice,
                    style: TextStyle(fontSize: 13, color: t.textSecondary),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (!status.enrolled)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: t.accentSolid,
              foregroundColor: t.accentForeground,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _isBusy ? null : () => _startEnableFlow(status),
            icon: _isBusy
                ? SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: t.accentForeground,
                    ),
                  )
                : const Icon(Icons.security),
            label: Text(l10n.two_factor_enable_button),
          )
        else ...[
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: t.textPrimary,
              side: BorderSide(color: t.outline),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _isBusy ? null : () => _regenerateRecoveryFlow(status),
            icon: const Icon(Icons.refresh),
            label: Text(l10n.two_factor_regenerate_recovery_button),
          ),
          if (!status.mandatory) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: t.statusUnhealthy,
                side: BorderSide(color: t.statusUnhealthy),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isBusy ? null : () => _disableFlow(status),
              icon: const Icon(Icons.remove_moderator_outlined),
              label: Text(l10n.two_factor_disable_button),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildEnrollmentView(
    AppTokens t,
    AppLocalizations l10n,
    TwoFactorSetup setup,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _enrollFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.two_factor_enrollment_instructions,
              style: TextStyle(fontSize: 15, color: t.textSecondary),
            ),
            const SizedBox(height: 20),
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: QrImageView(
                  data: setup.uri,
                  size: 200,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: t.textPrimary,
                side: BorderSide(color: t.outline),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isBusy
                  ? null
                  : () => _openAuthenticatorApp(setup.uri),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(l10n.two_factor_open_authenticator_button),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.two_factor_secret_label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: t.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.outline),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      setup.secret,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.two_factor_copy_secret,
                    icon: Icon(Icons.copy, color: t.accentSolid, size: 20),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: setup.secret),
                      );
                      if (mounted) {
                        _showSnackBar(
                          l10n.two_factor_secret_copied,
                          isError: false,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _codeController,
              enabled: !_isBusy,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              maxLength: 6,
              style: TextStyle(color: t.textPrimary),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: l10n.two_factor_code_label,
                labelStyle: TextStyle(color: t.textSecondary),
                filled: true,
                fillColor: t.inputFill,
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.outline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.outline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.accentSolid),
                ),
              ),
              validator: (value) {
                final code = value?.trim() ?? '';
                if (code.length != 6 || int.tryParse(code) == null) {
                  return l10n.two_factor_invalid_code;
                }
                return null;
              },
              onFieldSubmitted: (_) => _confirmEnableFlow(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: t.accentSolid,
                foregroundColor: t.accentForeground,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isBusy ? null : _confirmEnableFlow,
              child: _isBusy
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: t.accentForeground,
                      ),
                    )
                  : Text(l10n.two_factor_verify),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isBusy ? null : _cancelEnrollmentStep,
              child: Text(
                l10n.two_factor_cancel,
                style: TextStyle(color: t.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReauthDialog extends StatefulWidget {
  const _ReauthDialog({required this.requireTwoFactorCode});

  final bool requireTwoFactorCode;

  @override
  State<_ReauthDialog> createState() => _ReauthDialogState();
}

class _ReauthDialogState extends State<_ReauthDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  late bool _askTwoFactorCode;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _askTwoFactorCode = widget.requireTwoFactorCode;
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context)!;
    final authProvider = context.read<AuthProvider>();

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final result = await authProvider.reauthenticateForSecurity(
      password: _passwordController.text,
      totpCode: _askTwoFactorCode ? _codeController.text.trim() : null,
    );
    if (!mounted) return;

    switch (result.outcome) {
      case ReauthOutcome.success:
        Navigator.of(context).pop(true);
      case ReauthOutcome.invalidPassword:
        setState(() {
          _isSubmitting = false;
          _errorText = l10n.two_factor_reauth_invalid_password;
        });
      case ReauthOutcome.twoFactorCodeRequired:
        setState(() {
          _isSubmitting = false;
          _askTwoFactorCode = true;
          _errorText = null;
        });
      case ReauthOutcome.invalidTwoFactorCode:
        setState(() {
          _isSubmitting = false;
          _errorText = l10n.two_factor_invalid_code;
        });
      case ReauthOutcome.failed:
        setState(() {
          _isSubmitting = false;
          _errorText = result.apiError != null
              ? result.apiError!.localizedMessageWithDetail(l10n)
              : l10n.api_error_unknown;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.tokens;

    return PopScope(
      canPop: !_isSubmitting,
      child: AlertDialog(
      backgroundColor: t.dialogBackground,
      title: Text(
        l10n.two_factor_reauth_title,
        style: TextStyle(color: t.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _askTwoFactorCode
                    ? l10n.two_factor_reauth_password_and_code_message
                    : l10n.two_factor_reauth_password_message,
                style: TextStyle(color: t.textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                enabled: !_isSubmitting,
                obscureText: _obscurePassword,
                autofocus: true,
                style: TextStyle(color: t.textPrimary),
                textInputAction: _askTwoFactorCode
                    ? TextInputAction.next
                    : TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.password_label,
                  labelStyle: TextStyle(color: t.textSecondary),
                  filled: true,
                  fillColor: t.inputFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: t.outline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: t.outline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: t.accentSolid),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility
                          : Icons.visibility_off,
                      color: t.textSecondary,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return l10n.password_required_error;
                  }
                  return null;
                },
                onFieldSubmitted: (_) {
                  if (!_askTwoFactorCode) _submit();
                },
              ),
              if (_askTwoFactorCode) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _codeController,
                  enabled: !_isSubmitting,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  maxLength: 64,
                  style: TextStyle(color: t.textPrimary),
                  decoration: InputDecoration(
                    labelText: l10n.two_factor_code_label,
                    labelStyle: TextStyle(color: t.textSecondary),
                    filled: true,
                    fillColor: t.inputFill,
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.outline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.outline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: t.accentSolid),
                    ),
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return l10n.two_factor_invalid_code;
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _submit(),
                ),
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: TextStyle(
                    color: t.statusUnhealthy,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: Text(
            l10n.two_factor_cancel,
            style: TextStyle(color: t.textSecondary),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.accentSolid,
            foregroundColor: t.accentForeground,
          ),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.accentForeground,
                  ),
                )
              : Text(l10n.two_factor_continue),
        ),
      ],
    ),
    );
  }
}
