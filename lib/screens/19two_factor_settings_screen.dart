import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_error_localization.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_header.dart';
import '../widgets/app_snackbar.dart';

enum _BusyAction {
  none,
  enabling,
  confirming,
  regenerating,
  disabling,
  savingSession,
}

/// Manage TOTP two-step verification from an authenticated session:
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
  _BusyAction _busyAction = _BusyAction.none;
  bool _enrollmentInvalidCodeFailed = false;
  TwoFactorStatusResult? _statusResult;
  TwoFactorSetup? _activeSetup;

  bool get _isBusy => _busyAction != _BusyAction.none;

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

  Future<void> _reauthAndReloadStatus() async {
    if (_isBusy) return;
    final ok = await _ensureFreshAuth(requireTwoFactorCode: false);
    if (!mounted || !ok) return;
    await _loadStatus();
  }

  Future<void> _retryPersistSession() async {
    if (_isBusy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _busyAction = _BusyAction.savingSession);
    try {
      final saved = await context.read<AuthProvider>().retryPersistSession();
      if (!mounted) return;
      if (saved) {
        AppSnackBar.showSuccess(context, l10n.two_factor_session_saved_success);
      } else {
        AppSnackBar.showError(
          context,
          l10n.two_factor_unpersisted_session_warning,
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = _BusyAction.none);
    }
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
    if (status.verificationRequired) {
      final ok = await _ensureFreshAuth(requireTwoFactorCode: false);
      if (!mounted || !ok) return;
    }
    await _requestNewSetup();
  }

  Future<void> _requestNewSetup() async {
    if (_isBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final authProvider = context.read<AuthProvider>();

    setState(() => _busyAction = _BusyAction.enabling);
    late TwoFactorSetupResult result;
    try {
      result = await authProvider.startAuthenticatedTwoFactorSetup();
      if (!mounted) return;

      if (result.recentLoginRequired || result.challengeExpired) {
        setState(() => _busyAction = _BusyAction.none);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: false);
        if (!mounted || !ok) return;
        setState(() => _busyAction = _BusyAction.enabling);
        result = await authProvider.startAuthenticatedTwoFactorSetup();
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _busyAction = _BusyAction.none);
    }

    if (result.setup != null) {
      _codeController.clear();
      setState(() {
        _activeSetup = result.setup;
        _enrollmentInvalidCodeFailed = false;
      });
      return;
    }

    if (result.recentLoginRequired || result.challengeExpired) {
      AppSnackBar.showError(context, l10n.two_factor_reauth_required_error);
      return;
    }

    if (result.alreadyEnrolled) {
      AppSnackBar.showInfo(context, l10n.two_factor_already_enrolled);
      await _loadStatus();
      return;
    }

    if (result.disabled) {
      AppSnackBar.showError(context, l10n.two_factor_status_unavailable);
      await _loadStatus();
      return;
    }

    if (result.apiError != null) {
      AppSnackBar.showError(
        context,
        result.apiError!.localizedMessageWithDetail(l10n),
      );
      return;
    }

    AppSnackBar.showError(context, l10n.two_factor_enrollment_error);
  }

  Future<void> _confirmEnableFlow() async {
    if (_isBusy || _activeSetup == null) return;
    if (!_enrollFormKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context)!;
    final authProvider = context.read<AuthProvider>();
    final code = _codeController.text.trim();

    setState(() => _busyAction = _BusyAction.confirming);
    late TwoFactorConfirmResult result;
    try {
      result = await authProvider.confirmAuthenticatedTwoFactor(code);
      if (!mounted) return;

      if (result.outcome == TwoFactorConfirmOutcome.recentLoginRequired ||
          result.outcome == TwoFactorConfirmOutcome.sessionExpired) {
        setState(() => _busyAction = _BusyAction.none);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: false);
        if (!mounted || !ok) return;
        setState(() => _busyAction = _BusyAction.confirming);
        result = await authProvider.confirmAuthenticatedTwoFactor(code);
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _busyAction = _BusyAction.none);
    }

    switch (result.outcome) {
      case TwoFactorConfirmOutcome.success:
        // Wipe ephemeral TOTP secret and input immediately.
        setState(() {
          _activeSetup = null;
          _enrollmentInvalidCodeFailed = false;
        });
        _codeController.clear();
        if (result.recoveryCodes.isNotEmpty) {
          await _showAndAcknowledgeRecoveryCodes(result.recoveryCodes);
        }
        if (!mounted) return;
        AppSnackBar.showSuccess(context, l10n.two_factor_enabled_success);
        await _loadStatus();
      case TwoFactorConfirmOutcome.invalidCode:
        setState(() => _enrollmentInvalidCodeFailed = true);
        AppSnackBar.showError(context, l10n.two_factor_invalid_code);
      case TwoFactorConfirmOutcome.recentLoginRequired:
      case TwoFactorConfirmOutcome.sessionExpired:
        AppSnackBar.showError(context, l10n.two_factor_reauth_required_error);
      case TwoFactorConfirmOutcome.rateLimited:
        AppSnackBar.showError(context, l10n.api_error_rate_limited);
      case TwoFactorConfirmOutcome.noToken:
        AppSnackBar.showError(context, l10n.login_error_no_token);
      case TwoFactorConfirmOutcome.failed:
        AppSnackBar.showError(
          context,
          result.apiError != null
              ? result.apiError!.localizedMessageWithDetail(l10n)
              : l10n.two_factor_enrollment_error,
        );
    }
  }

  Future<void> _regenerateRecoveryFlow(TwoFactorStatus status) async {
    if (_isBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _showConfirmDialog(
      title: l10n.two_factor_regenerate_confirm_title,
      message: l10n.two_factor_regenerate_confirm_message,
      confirmLabel: l10n.two_factor_regenerate_confirm_action,
      destructive: false,
    );
    if (!mounted || !confirmed) return;

    final authProvider = context.read<AuthProvider>();
    if (status.verificationRequired) {
      final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
      if (!mounted || !ok) return;
    }

    setState(() => _busyAction = _BusyAction.regenerating);
    late TwoFactorRecoveryCodesResult result;
    try {
      result = await authProvider.regenerateTwoFactorRecoveryCodes();
      if (!mounted) return;

      if (result.outcome == TwoFactorRecoveryCodesOutcome.recentLoginRequired ||
          result.outcome == TwoFactorRecoveryCodesOutcome.authRejected) {
        setState(() => _busyAction = _BusyAction.none);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
        if (!mounted || !ok) return;
        setState(() => _busyAction = _BusyAction.regenerating);
        result = await authProvider.regenerateTwoFactorRecoveryCodes();
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _busyAction = _BusyAction.none);
    }

    switch (result.outcome) {
      case TwoFactorRecoveryCodesOutcome.success:
        await _showAndAcknowledgeRecoveryCodes(result.recoveryCodes);
        if (!mounted) return;
        await _loadStatus();
      case TwoFactorRecoveryCodesOutcome.recentLoginRequired:
        AppSnackBar.showError(context, l10n.two_factor_reauth_required_error);
      case TwoFactorRecoveryCodesOutcome.authRejected:
      case TwoFactorRecoveryCodesOutcome.failed:
        AppSnackBar.showError(
          context,
          result.apiError != null
              ? result.apiError!.localizedMessageWithDetail(l10n)
              : l10n.api_error_unknown,
        );
    }
  }

  Future<void> _disableFlow(TwoFactorStatus status) async {
    if (_isBusy || status.mandatory) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _showConfirmDialog(
      title: l10n.two_factor_disable_confirm_title,
      message: l10n.two_factor_disable_confirm_message,
      confirmLabel: l10n.two_factor_disable_confirm_action,
      destructive: true,
    );
    if (!mounted || !confirmed) return;

    final authProvider = context.read<AuthProvider>();
    if (status.verificationRequired) {
      final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
      if (!mounted || !ok) return;
    }

    setState(() => _busyAction = _BusyAction.disabling);
    late TwoFactorDisableResult result;
    try {
      result = await authProvider.disableTwoFactor();
      if (!mounted) return;

      if (result.outcome == TwoFactorDisableOutcome.recentLoginRequired ||
          result.outcome == TwoFactorDisableOutcome.authRejected) {
        setState(() => _busyAction = _BusyAction.none);
        final ok = await _ensureFreshAuth(requireTwoFactorCode: true);
        if (!mounted || !ok) return;
        setState(() => _busyAction = _BusyAction.disabling);
        result = await authProvider.disableTwoFactor();
        if (!mounted) return;
      }
    } finally {
      if (mounted) setState(() => _busyAction = _BusyAction.none);
    }

    switch (result.outcome) {
      case TwoFactorDisableOutcome.success:
        AppSnackBar.showSuccess(context, l10n.two_factor_disabled_success);
        await _loadStatus();
      case TwoFactorDisableOutcome.mandatory:
        AppSnackBar.showError(context, l10n.two_factor_mandatory_notice);
        await _loadStatus();
      case TwoFactorDisableOutcome.recentLoginRequired:
        AppSnackBar.showError(context, l10n.two_factor_reauth_required_error);
      case TwoFactorDisableOutcome.noToken:
        AppSnackBar.showError(context, l10n.login_error_no_token);
      case TwoFactorDisableOutcome.authRejected:
      case TwoFactorDisableOutcome.failed:
        AppSnackBar.showError(
          context,
          result.apiError != null
              ? result.apiError!.localizedMessageWithDetail(l10n)
              : l10n.api_error_unknown,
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
          _DialogButtons(
            secondaryLabel: l10n.two_factor_cancel,
            onSecondary: () => Navigator.of(dialogContext).pop(false),
            primaryLabel: confirmLabel,
            onPrimary: () => Navigator.of(dialogContext).pop(true),
            destructive: destructive,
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
        bool hasSavedCodes = false;
        String? ackError;
        bool authExpired = false;
        bool retriedAfterReauth = false;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> onConfirmSaved() async {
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

            final canProceed = !isAcknowledging && (hasSavedCodes || authExpired);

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
                      AppSecondaryButton(
                        icon: Icons.copy,
                        label: l10n.two_factor_copy_recovery_codes,
                        height: 48,
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: codes.join('\n')),
                          );
                          if (dialogContext.mounted) {
                            setDialogState(() => hasSavedCodes = true);
                          }
                          if (mounted) {
                            AppSnackBar.showSuccess(
                              this.context,
                              l10n.two_factor_recovery_codes_copied,
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        value: hasSavedCodes,
                        onChanged: isAcknowledging
                            ? null
                            : (checked) {
                                setDialogState(
                                  () => hasSavedCodes = checked == true,
                                );
                              },
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: t.accentSolid,
                        checkColor: t.accentForeground,
                        title: Text(
                          l10n.two_factor_recovery_saved_checkbox,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 13,
                          ),
                        ),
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
                  _DialogButtons(
                    primaryLabel: authExpired
                        ? l10n.two_factor_continue
                        : (ackError != null
                            ? l10n.two_factor_retry
                            : l10n.two_factor_recovery_saved_button),
                    onPrimary: canProceed ? onConfirmSaved : null,
                    isLoading: isAcknowledging,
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
      AppSnackBar.showError(context, l10n.two_factor_open_authenticator_error);
      return;
    }

    try {
      final launched = widget.launchAuthenticatorUri != null
          ? await widget.launchAuthenticatorUri!(uri)
          : await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        AppSnackBar.showError(
          context,
          l10n.two_factor_open_authenticator_error,
        );
      }
    } catch (_) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          l10n.two_factor_open_authenticator_error,
        );
      }
    }
  }

  Future<void> _pasteCodeFromClipboard() async {
    HapticFeedback.selectionClick();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final digits = (data?.text ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final clipped = digits.length > 6 ? digits.substring(0, 6) : digits;
    _codeController.text = clipped;
    _codeController.selection = TextSelection.collapsed(offset: clipped.length);
  }

  void _cancelEnrollmentStep() {
    if (_isBusy) return;
    setState(() {
      _activeSetup = null;
      _enrollmentInvalidCodeFailed = false;
      _codeController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.tokens;
    final hasUnpersistedSession =
        context.watch<AuthProvider>().hasUnpersistedSessionToken;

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
                AppHeader(
                  title: _activeSetup != null
                      ? l10n.two_factor_enrollment_title
                      : l10n.two_factor_title,
                  onBack: _isBusy
                      ? null
                      : () {
                          if (_activeSetup != null) {
                            _cancelEnrollmentStep();
                          } else {
                            Navigator.pop(context);
                          }
                        },
                ),
                if (_isBusy)
                  LinearProgressIndicator(
                    minHeight: 2,
                    color: t.accentSolid,
                    backgroundColor: t.outline,
                  ),
                if (hasUnpersistedSession)
                  _buildUnpersistedSessionBanner(t, l10n),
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

  Widget _buildUnpersistedSessionBanner(AppTokens t, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.statusWarning),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.two_factor_unpersisted_session_warning,
              style: TextStyle(color: t.textPrimary, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: t.accentSolid,
                  foregroundColor: t.accentForeground,
                ),
                onPressed: _isBusy ? null : _retryPersistSession,
                child: _busyAction == _BusyAction.savingSession
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: t.accentForeground,
                        ),
                      )
                    : Text(l10n.two_factor_save_session_retry_button),
              ),
            ),
          ],
        ),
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
        // Nothing is being changed yet: say what confirming is for, since the
        // card's only way forward is the "Confirm identity" button.
        return _buildErrorCard(
          t,
          l10n,
          l10n.two_factor_status_reauth_message,
          offerReauth: true,
        );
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

  Widget _buildErrorCard(
    AppTokens t,
    AppLocalizations l10n,
    String message, {
    bool offerReauth = false,
  }) {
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
              if (offerReauth) ...[
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accentSolid,
                    foregroundColor: t.accentForeground,
                  ),
                  onPressed: _isBusy ? null : _reauthAndReloadStatus,
                  child: Text(l10n.two_factor_status_reauth_button),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.textPrimary,
                    side: BorderSide(color: t.outline),
                  ),
                  onPressed: _isBusy ? null : _loadStatus,
                  child: Text(l10n.two_factor_retry),
                ),
              ] else
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accentSolid,
                    foregroundColor: t.accentForeground,
                  ),
                  onPressed: _isBusy ? null : _loadStatus,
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
            icon: _busyAction == _BusyAction.enabling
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
            icon: _busyAction == _BusyAction.regenerating
                ? SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: t.textPrimary,
                    ),
                  )
                : const Icon(Icons.refresh),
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
              icon: _busyAction == _BusyAction.disabling
                  ? SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: t.statusUnhealthy,
                      ),
                    )
                  : const Icon(Icons.remove_moderator_outlined),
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
            // On mobile, the authenticator app is typically on the same device,
            // so opening the otpauth:// URI directly is the primary setup path.
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: t.accentSolid,
                foregroundColor: t.accentForeground,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed:
                  _isBusy ? null : () => _openAuthenticatorApp(setup.uri),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(l10n.two_factor_open_authenticator_button),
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
                  size: 180,
                  backgroundColor: Colors.white,
                ),
              ),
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
                      HapticFeedback.selectionClick();
                      await Clipboard.setData(
                        ClipboardData(text: setup.secret),
                      );
                      if (mounted) {
                        AppSnackBar.showSuccess(
                          context,
                          l10n.two_factor_secret_copied,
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
                suffixIcon: IconButton(
                  tooltip: l10n.two_factor_paste_code,
                  icon: Icon(Icons.paste, color: t.accentSolid, size: 20),
                  onPressed: _isBusy ? null : _pasteCodeFromClipboard,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.outlineStrong, width: 1.2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.outlineStrong, width: 1.2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: t.accentSolid, width: 1.8),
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
            if (_enrollmentInvalidCodeFailed) ...[
              const SizedBox(height: 12),
              Text(
                l10n.two_factor_enrollment_code_expired_hint,
                style: TextStyle(color: t.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.textPrimary,
                  side: BorderSide(color: t.outline),
                ),
                onPressed: _isBusy ? null : _requestNewSetup,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(l10n.two_factor_restart_enrollment_button),
              ),
            ],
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
              child: _busyAction == _BusyAction.confirming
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
  bool _useRecoveryCode = false;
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

  void _toggleRecoveryMode() {
    if (_isSubmitting) return;
    setState(() {
      _useRecoveryCode = !_useRecoveryCode;
      _codeController.clear();
    });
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
    final dialogInputFill =
        t.inputFill == t.dialogBackground ? t.scaffoldBase : t.inputFill;

    return PopScope(
      canPop: !_isSubmitting,
      child: AlertDialog(
        backgroundColor: t.dialogBackground,
        title: Text(
          l10n.two_factor_reauth_title,
          style: TextStyle(color: t.textPrimary),
        ),
        content: SingleChildScrollView(
          child: AutofillGroup(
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
                    autofillHints: const [AutofillHints.password],
                    style: TextStyle(color: t.textPrimary),
                    textInputAction: _askTwoFactorCode
                        ? TextInputAction.next
                        : TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: l10n.password_label,
                      labelStyle: TextStyle(color: t.textSecondary),
                      filled: true,
                      fillColor: dialogInputFill,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: t.outlineStrong, width: 1.2),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: t.outlineStrong, width: 1.2),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: t.accentSolid, width: 1.8),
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
                      keyboardType: _useRecoveryCode
                          ? TextInputType.text
                          : TextInputType.number,
                      textInputAction: TextInputAction.done,
                      maxLength: _useRecoveryCode ? 64 : 6,
                      autofillHints: _useRecoveryCode
                          ? null
                          : const [AutofillHints.oneTimeCode],
                      inputFormatters: _useRecoveryCode
                          ? null
                          : [FilteringTextInputFormatter.digitsOnly],
                      style: TextStyle(color: t.textPrimary),
                      decoration: InputDecoration(
                        labelText: _useRecoveryCode
                            ? l10n.two_factor_recovery_code_label
                            : l10n.two_factor_code_label,
                        helperText: l10n.two_factor_code_or_recovery_hint,
                        helperMaxLines: 2,
                        helperStyle: TextStyle(
                          color: t.textSecondary,
                          fontSize: 12,
                        ),
                        labelStyle: TextStyle(color: t.textSecondary),
                        filled: true,
                        fillColor: dialogInputFill,
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: t.outlineStrong, width: 1.2),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: t.outlineStrong, width: 1.2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: t.accentSolid, width: 1.8),
                        ),
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (_useRecoveryCode) {
                          if (trimmed.isEmpty || trimmed.length > 64) {
                            return l10n.two_factor_invalid_code;
                          }
                          return null;
                        }
                        if (trimmed.length != 6 ||
                            int.tryParse(trimmed) == null) {
                          return l10n.two_factor_invalid_code;
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isSubmitting ? null : _toggleRecoveryMode,
                        child: Text(
                          _useRecoveryCode
                              ? l10n.two_factor_use_authenticator_code
                              : l10n.two_factor_use_recovery_code,
                          style: TextStyle(color: t.textAccent, fontSize: 12),
                        ),
                      ),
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
        ),
        actions: [
          _DialogButtons(
            secondaryLabel: l10n.two_factor_cancel,
            onSecondary:
                _isSubmitting ? null : () => Navigator.of(context).pop(false),
            primaryLabel: l10n.two_factor_continue,
            onPrimary: _submit,
            isLoading: _isSubmitting,
          ),
        ],
      ),
    );
  }
}

/// Dialog actions laid out like the rest of the app: a single action spans
/// the full width, and a cancel + confirm pair splits it into equal halves
/// (secondary on the left, primary on the right). When a label would not fit
/// in half the width (long German or Russian words), both buttons stack at
/// full width with the primary action on top instead of truncating.
class _DialogButtons extends StatelessWidget {
  const _DialogButtons({
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.destructive = false,
    this.isLoading = false,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool destructive;
  final bool isLoading;

  static const double _height = 48;
  static const double _gap = 12;

  // AlertDialog defaults: 40 px horizontal inset, 560 px max width and 24 px
  // actions padding; App*Button pads its label by 16 px on each side.
  static const double _dialogInset = 40;
  static const double _dialogMaxWidth = 560;
  static const double _actionsPadding = 24;
  static const double _labelPadding = 16;

  /// AlertDialog sizes itself with IntrinsicWidth, which rules out a
  /// LayoutBuilder here, so the width is estimated from the screen instead.
  bool _labelsFitSideBySide(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dialogWidth =
        (screenWidth - 2 * _dialogInset).clamp(0.0, _dialogMaxWidth);
    final halfLabelWidth =
        (dialogWidth - 2 * _actionsPadding - _gap) / 2 - 2 * _labelPadding;
    final style = DefaultTextStyle.of(context).style.merge(
          const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        );
    bool fits(String label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width <= halfLabelWidth;
    }

    return fits(primaryLabel) && fits(secondaryLabel!);
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppPrimaryButton(
      label: primaryLabel,
      onPressed: onPrimary,
      isLoading: isLoading,
      destructive: destructive,
      height: _height,
    );

    Widget child;
    if (secondaryLabel == null) {
      child = primary;
    } else {
      final secondary = AppSecondaryButton(
        label: secondaryLabel!,
        onPressed: onSecondary,
        height: _height,
      );
      child = _labelsFitSideBySide(context)
          ? Row(
              children: [
                Expanded(child: secondary),
                const SizedBox(width: _gap),
                Expanded(child: primary),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                primary,
                const SizedBox(height: 8),
                secondary,
              ],
            );
    }

    // AlertDialog lays its actions out in an OverflowBar with loosened
    // constraints; an infinite-width box takes the dialog's full width.
    return SizedBox(width: double.infinity, child: child);
  }
}
