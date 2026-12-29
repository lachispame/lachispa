import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Centralized SnackBar helper backed by [AppTokens], replacing duplicated
/// `_showErrorSnackBar` / `_showSuccessSnackBar` helpers across screens.
class AppSnackBar {
  AppSnackBar._();

  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    final t = context.tokens;
    _show(
      context,
      message: message,
      icon: Icons.error_outline,
      backgroundColor: t.statusUnhealthy.withValues(alpha: 0.92),
      duration: duration,
    );
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    final t = context.tokens;
    _show(
      context,
      message: message,
      icon: Icons.check_circle_outline,
      backgroundColor: t.statusHealthy.withValues(alpha: 0.92),
      duration: duration,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    final t = context.tokens;
    _show(
      context,
      message: message,
      icon: Icons.info_outline,
      backgroundColor: t.accentSolid.withValues(alpha: 0.92),
      duration: duration,
    );
  }

  static void _show(
    BuildContext context, {
    required String message,
    required IconData icon,
    required Color backgroundColor,
    required Duration duration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            // White foreground on saturated status/accent surface.
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white),
                overflow: TextOverflow.ellipsis,
                maxLines: 3,
              ),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: duration,
      ),
    );
  }
}
