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
      backgroundColor: t.statusUnhealthy,
      foregroundColor: _foregroundFor(t.statusUnhealthy),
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
      backgroundColor: t.statusHealthy,
      // Most themes use a light success green that needs dark text, but Pizza
      // Day's basil green is dark enough for white: pick by contrast.
      foregroundColor: _foregroundFor(t.statusHealthy),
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
      backgroundColor: t.accentSolid,
      foregroundColor: _foregroundFor(t.accentSolid),
      duration: duration,
    );
  }

  static const Color _darkForeground = Color(0xFF111827);

  /// White text unless the background is too light for it: below a 3.5:1
  /// contrast ratio against white (for example the Dark theme's error red)
  /// the dark foreground is used instead.
  static Color _foregroundFor(Color background) {
    final contrastWithWhite = 1.05 / (background.computeLuminance() + 0.05);
    return contrastWithWhite < 3.5 ? _darkForeground : Colors.white;
  }

  static void _show(
    BuildContext context, {
    required String message,
    required IconData icon,
    required Color backgroundColor,
    required Duration duration,
    Color foregroundColor = Colors.white,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: foregroundColor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: foregroundColor),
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
