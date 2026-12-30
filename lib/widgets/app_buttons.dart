import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// Primary CTA button built on Material + [InkWell] with [AppTokens],
/// keyboard focus, [Semantics], loading state, and optional subtle haptics.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.enableHaptics = true,
    this.height = 52,
    this.borderRadius = 14,
    this.semanticLabel,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool enableHaptics;
  final double height;
  final double borderRadius;
  final String? semanticLabel;

  /// Paints the button with [AppTokens.statusUnhealthy] instead of the accent
  /// gradient, for irreversible actions such as disabling a security feature.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onPressed != null && !isLoading;
    final radius = BorderRadius.circular(borderRadius);
    final glow = destructive ? t.statusUnhealthy : t.accentSolid;
    final foreground = destructive ? Colors.white : t.accentForeground;

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: height,
          decoration: BoxDecoration(
            gradient: enabled && !destructive ? t.accentGradient : null,
            color: enabled
                ? (destructive ? t.statusUnhealthy : null)
                : t.surface,
            borderRadius: radius,
            border: enabled ? null : Border.all(color: t.outline),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: glow.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: t.ctaShadow,
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: enabled
                ? () {
                    if (enableHaptics) {
                      HapticFeedback.lightImpact();
                    }
                    onPressed!();
                  }
                : null,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          // The loading state swaps the gradient for
                          // t.surface, which equals t.accentForeground in
                          // the Light and Pizza Day themes.
                          color: t.textPrimary,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icon != null) ...[
                            Icon(
                              icon,
                              size: 20,
                              color: enabled
                                  ? foreground
                                  : t.textSecondary,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: ExcludeSemantics(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: enabled
                                      ? foreground
                                      : t.textSecondary,
                                ),
                              ),
                            ),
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

/// Secondary outlined surface button built on Material + [InkWell] with
/// [AppTokens], keyboard focus, [Semantics], and optional subtle haptics.
class AppSecondaryButton extends StatelessWidget {
  const AppSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.enableHaptics = true,
    this.height = 52,
    this.borderRadius = 14,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool enableHaptics;
  final double height;
  final double borderRadius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final enabled = onPressed != null && !isLoading;
    final radius = BorderRadius.circular(borderRadius);

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: height,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: radius,
            border: Border.all(
              color: enabled ? t.outlineStrong : t.outline,
              width: 1,
            ),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: enabled
                ? () {
                    if (enableHaptics) {
                      HapticFeedback.selectionClick();
                    }
                    onPressed!();
                  }
                : null,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: t.textPrimary,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icon != null) ...[
                            Icon(
                              icon,
                              size: 20,
                              color:
                                  enabled ? t.textPrimary : t.textSecondary,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: ExcludeSemantics(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      enabled ? t.textPrimary : t.textSecondary,
                                ),
                              ),
                            ),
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
