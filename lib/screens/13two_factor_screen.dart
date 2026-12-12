import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/api/api_error_localization.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import '6home_screen.dart';

/// TOTP verification and first-time enrollment for LNbits 1.7.
class TwoFactorScreen extends StatefulWidget {
  const TwoFactorScreen({super.key});

  @override
  State<TwoFactorScreen> createState() => _TwoFactorScreenState();
}

class _TwoFactorScreenState extends State<TwoFactorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  bool _isSubmitting = false;
  bool _isPreparingEnrollment = false;
  TwoFactorSetup? _setup;

  @override
  void initState() {
    super.initState();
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

    setState(() => _isPreparingEnrollment = true);
    final setup = await provider.prepareTwoFactorEnrollment();
    if (!mounted) return;

    setState(() {
      _setup = setup;
      _isPreparingEnrollment = false;
    });

    if (setup == null) {
      final l10n = AppLocalizations.of(context)!;
      _showError(
        provider.errorMessage ?? l10n.two_factor_enrollment_instructions,
      );
    }
  }

  void _cancel() {
    context.read<AuthProvider>().cancelTwoFactor();
    Navigator.of(context).pop();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final provider = context.read<AuthProvider>();
    final success = await provider.completeTwoFactor(
      _codeController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (!success) {
      final l10n = AppLocalizations.of(context)!;
      final apiError = provider.apiError;
      _showError(
        apiError != null
            ? apiError.localizedMessageWithDetail(l10n)
            : (provider.errorMessage ?? l10n.two_factor_invalid_code),
      );
      return;
    }

    final codes = provider.twoFactorRecoveryCodes;
    if (codes != null && codes.isNotEmpty) {
      await _showRecoveryCodes(codes);
      await provider.acknowledgeTwoFactorRecovery();
      provider.clearTwoFactorRecoveryCodes();
    }

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const HomeScreen()),
      (route) => false,
    );
  }

  Future<void> _showRecoveryCodes(List<String> codes) async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.two_factor_recovery_title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.two_factor_recovery_instructions),
              const SizedBox(height: 16),
              SelectableText(
                codes.join('\n'),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.two_factor_continue),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  String? _validateCode(String? value) {
    final code = value?.trim() ?? '';
    if (code.length != 6 || int.tryParse(code) == null) {
      return AppLocalizations.of(context)!.two_factor_invalid_code;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          provider.twoFactorEnrollmentRequired
              ? l10n.two_factor_enrollment_title
              : l10n.two_factor_title,
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: l10n.two_factor_cancel,
          onPressed: _isSubmitting ? null : _cancel,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  provider.twoFactorEnrollmentRequired
                      ? l10n.two_factor_enrollment_instructions
                      : l10n.two_factor_instructions,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                if (_isPreparingEnrollment)
                  const Center(child: CircularProgressIndicator())
                else if (_setup != null) ...[
                  Center(
                    child: QrImageView(
                      data: _setup!.uri,
                      size: 200,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.two_factor_secret_label,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    _setup!.secret,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                TextFormField(
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  maxLength: 6,
                  autofocus: true,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: l10n.two_factor_code_label,
                    border: const OutlineInputBorder(),
                    counterText: '',
                  ),
                  validator: _validateCode,
                  onFieldSubmitted: (_) {
                    if (!_isSubmitting) _submit();
                  },
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.two_factor_verify),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
