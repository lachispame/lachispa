import '../../l10n/generated/app_localizations.dart';
import 'api_error.dart';

/// Localized presentation of [ApiError] for the UI layer.
///
/// Services never build user-facing messages; screens call this extension so a
/// new error kind only needs one entry in `ApiErrorKind` plus its translations.
extension ApiErrorLocalization on ApiError {
  String localizedMessage(AppLocalizations l10n) {
    switch (kind) {
      case ApiErrorKind.unauthenticated:
        return l10n.api_error_unauthenticated;
      case ApiErrorKind.forbidden:
        return l10n.api_error_forbidden;
      case ApiErrorKind.registrationDisabled:
        return l10n.api_error_registration_disabled;
      case ApiErrorKind.accountDisabled:
        return l10n.api_error_account_disabled;
      case ApiErrorKind.walletKeyStale:
        return l10n.api_error_wallet_key_stale;
      case ApiErrorKind.rateLimited:
        return l10n.api_error_rate_limited;
      case ApiErrorKind.validation:
        return l10n.api_error_validation;
      case ApiErrorKind.serverError:
        return l10n.api_error_server;
      case ApiErrorKind.network:
        return l10n.api_error_network;
      case ApiErrorKind.unknown:
        return l10n.api_error_unknown;
    }
  }

  /// Includes the server `detail` only for kinds where it explains the failure.
  String localizedMessageWithDetail(AppLocalizations l10n) {
    final base = localizedMessage(l10n);
    final value = detail?.trim();
    if (value == null || value.isEmpty) return base;

    switch (kind) {
      case ApiErrorKind.forbidden:
      case ApiErrorKind.registrationDisabled:
      case ApiErrorKind.accountDisabled:
      case ApiErrorKind.validation:
      case ApiErrorKind.unknown:
        return '$base\n\n$value';
      default:
        return base;
    }
  }
}
