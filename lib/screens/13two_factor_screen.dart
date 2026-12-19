import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/api/api_error_localization.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../theme/app_tokens.dart';
import '6home_screen.dart';

/// TOTP verification and first-time enrollment for LNbits 1.7.
class TwoFactorScreen extends StatefulWidget {
  const TwoFactorScreen({super.key, this.onAuthenticated});

  /// Optional callback invoked once 2FA (and any recovery acknowledgement)
  /// completes, allowing the caller to persist opt-in credentials cleanly.
  final Future<void> Function()? onAuthenticated;

  @override
  State<TwoFactorScreen> createState() => _TwoFactorScreenState();
}

class _TwoFactorScreenState extends State<TwoFactorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  bool _isSubmitting = false;
  bool _isPreparingEnrollment = false;
  bool _useRecoveryCode = false;
  bool _enrollmentFailed = false;
  TwoFactorSetup? _setup;
  int? _attemptId;

  @override
  void initState() {
    super.initState();
    _attemptId = context.read<AuthProvider>().activeTwoFactorAttemptId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prepareEnrollmentIfNeeded();
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _prepareEnrollmentIfNeeded() async {
    final provider = context.read<AuthProvider>();
    if (!provider.twoFactorEnrollmentRequired) return;

    setState(() {
      _isPreparingEnrollment = true;
      _enrollmentFailed = false;
    });
    final setup = await provider.prepareTwoFactorEnrollment();
    if (!mounted) return;

    setState(() {
      _setup = setup;
      _isPreparingEnrollment = false;
      _enrollmentFailed = setup == null;
    });

    if (setup == null) {
      final l10n = AppLocalizations.of(context)!;
      if (provider.failureReason ==
          LoginFailureReason.twoFactorChallengeExpired) {
        _showError(l10n.two_factor_challenge_expired);
        Navigator.of(context).pop();
        return;
      }
      _showError(l10n.two_factor_enrollment_error);
    }
  }

  void _cancel() {
    if (_isSubmitting) return;
    context.read<AuthProvider>().cancelTwoFactor(attemptId: _attemptId);
    Navigator.of(context).pop();
  }

  void _toggleRecoveryMode() {
    if (_isSubmitting) return;
    setState(() {
      _useRecoveryCode = !_useRecoveryCode;
      _codeController.clear();
    });
    _formKey.currentState?.reset();
  }

  Future<void> _submit() async {
    if (_isSubmitting || _isPreparingEnrollment) return;
    final provider = context.read<AuthProvider>();
    if (provider.twoFactorEnrollmentRequired && _setup == null) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final success = await provider.completeTwoFactor(
      _codeController.text.trim(),
    );
    if (!mounted) return;

    if (!success) {
      setState(() => _isSubmitting = false);
      final l10n = AppLocalizations.of(context)!;
      final failureReason = provider.failureReason;
      if (failureReason == LoginFailureReason.twoFactorChallengeExpired) {
        _showError(l10n.two_factor_challenge_expired);
        Navigator.of(context).pop();
        return;
      }
      if (failureReason == LoginFailureReason.twoFactorInvalidCode) {
        _showError(l10n.two_factor_invalid_code);
        return;
      }
      if (failureReason == LoginFailureReason.noToken) {
        _showError(l10n.login_error_no_token);
        return;
      }
      final apiError = provider.apiError;
      _showError(
        apiError != null
            ? apiError.localizedMessageWithDetail(l10n)
            : l10n.two_factor_invalid_code,
      );
      return;
    }

    final codes = provider.twoFactorRecoveryCodes;
    if (codes != null && codes.isNotEmpty) {
      final acknowledged = await _showAndAcknowledgeRecoveryCodes(codes);
      if (!mounted) return;
      if (!acknowledged) {
        // Acknowledgement was rejected because the session is no longer
        // recent enough (LNbits 120 s threshold). Clear the session and return
        // to login so the user is never trapped in the dialog.
        provider.clearTwoFactorRecoveryCodes();
        await provider.logout();
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }
    }

    if (widget.onAuthenticated != null) {
      try {
        await widget.onAuthenticated!().timeout(const Duration(seconds: 5));
      } catch (_) {}
    }

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HomeScreen()),
      (route) => false,
    );
  }

  /// Displays recovery codes and requires explicit confirmation + server
  /// acknowledgement before continuing. System Back cannot dismiss the dialog;
  /// transient network errors stay retryable, while an auth rejection (401/403
  /// after the server's recent-auth window expires) lets the user return to
  /// login cleanly after saving their codes.
  Future<bool> _showAndAcknowledgeRecoveryCodes(List<String> codes) async {
    final l10n = AppLocalizations.of(context)!;
    final t = context.tokens;
    final provider = context.read<AuthProvider>();

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool isAcknowledging = false;
        String? ackError;
        bool requiresFreshLogin = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> onContinue() async {
              if (isAcknowledging) return;
              if (requiresFreshLogin) {
                Navigator.of(dialogContext).pop(false);
                return;
              }
              setDialogState(() {
                isAcknowledging = true;
                ackError = null;
              });
              final ackResult = await provider.acknowledgeTwoFactorRecovery();
              if (!dialogContext.mounted) return;
              switch (ackResult) {
                case RecoveryAckResult.ok:
                  provider.clearTwoFactorRecoveryCodes();
                  Navigator.of(dialogContext).pop(true);
                case RecoveryAckResult.authRejected:
                  setDialogState(() {
                    isAcknowledging = false;
                    requiresFreshLogin = true;
                    ackError = l10n.two_factor_challenge_expired;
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
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                            requiresFreshLogin
                                ? l10n.two_factor_cancel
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
    return result == true;
  }

  void _showError(String message) {
    if (!mounted) return;
    final t = context.tokens;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: t.statusUnhealthy,
      ),
    );
  }

  String? _validateCode(String? value) {
    final l10n = AppLocalizations.of(context)!;
    final code = value?.trim() ?? '';
    if (_useRecoveryCode) {
      if (code.isEmpty || code.length > 64) {
        return l10n.two_factor_invalid_code;
      }
      return null;
    }
    if (code.length != 6 || int.tryParse(code) == null) {
      return l10n.two_factor_invalid_code;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = context.tokens;
    final provider = context.watch<AuthProvider>();
    final enrollmentRequired = provider.twoFactorEnrollmentRequired;
    final canSubmit = !_isSubmitting &&
        !_isPreparingEnrollment &&
        (!enrollmentRequired || _setup != null);

    return PopScope(
      canPop: !_isSubmitting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          context.read<AuthProvider>().cancelTwoFactor(attemptId: _attemptId);
        }
      },
      child: Scaffold(
        backgroundColor: t.scaffoldBase,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: t.textPrimary,
          title: Text(
            enrollmentRequired
                ? l10n.two_factor_enrollment_title
                : l10n.two_factor_title,
            style: TextStyle(color: t.textPrimary),
          ),
          leading: IconButton(
            icon: Icon(Icons.close, color: t.textPrimary),
            tooltip: l10n.two_factor_cancel,
            onPressed: _isSubmitting ? null : _cancel,
          ),
        ),
        body: Container(
          decoration: BoxDecoration(gradient: t.backgroundGradient),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      enrollmentRequired
                          ? l10n.two_factor_enrollment_instructions
                          : (_useRecoveryCode
                              ? l10n.two_factor_recovery_code_instructions
                              : l10n.two_factor_instructions),
                      style: TextStyle(
                        fontSize: 16,
                        color: t.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_isPreparingEnrollment)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: t.accentSolid,
                          ),
                        ),
                      )
                    else if (enrollmentRequired && _enrollmentFailed) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: t.statusUnhealthy),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.two_factor_enrollment_error,
                              style: TextStyle(color: t.statusUnhealthy),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: _cancel,
                                  child: Text(
                                    l10n.two_factor_cancel,
                                    style: TextStyle(color: t.textSecondary),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: t.accentSolid,
                                    foregroundColor: t.accentForeground,
                                  ),
                                  onPressed: _prepareEnrollmentIfNeeded,
                                  child: Text(l10n.two_factor_retry),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ] else if (_setup != null) ...[
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: QrImageView(
                            data: _setup!.uri,
                            size: 200,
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
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.outline),
                        ),
                        child: SelectableText(
                          _setup!.secret,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    TextFormField(
                      controller: _codeController,
                      enabled: canSubmit,
                      keyboardType: _useRecoveryCode
                          ? TextInputType.text
                          : TextInputType.number,
                      textInputAction: TextInputAction.done,
                      maxLength: _useRecoveryCode ? 64 : 6,
                      autofocus: !enrollmentRequired,
                      style: TextStyle(color: t.textPrimary),
                      inputFormatters: _useRecoveryCode
                          ? null
                          : [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: _useRecoveryCode
                            ? l10n.two_factor_recovery_code_label
                            : l10n.two_factor_code_label,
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
                        counterText: '',
                      ),
                      validator: _validateCode,
                      onFieldSubmitted: (_) {
                        if (canSubmit) _submit();
                      },
                    ),
                    if (!enrollmentRequired) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _isSubmitting ? null : _toggleRecoveryMode,
                          child: Text(
                            _useRecoveryCode
                                ? l10n.two_factor_use_authenticator_code
                                : l10n.two_factor_use_recovery_code,
                            style: TextStyle(color: t.textAccent),
                          ),
                        ),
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
                      onPressed: canSubmit ? _submit : null,
                      child: _isSubmitting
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
