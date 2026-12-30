import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// Unified top header used across LaChispa screens.
///
/// Provides a 48x48 Material + InkWell back button (`Icons.arrow_back`),
/// consistent title typography without looping glow animations, and an optional
/// [trailing] widget (for example an [AppHeaderIconButton]).
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.onBack,
    this.showBackButton = true,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    this.enableHaptics = false,
  });

  final String title;
  final VoidCallback? onBack;
  final bool showBackButton;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final backTooltip = MaterialLocalizations.of(context).backButtonTooltip;

    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (showBackButton) ...[
            AppHeaderIconButton(
              icon: Icons.arrow_back,
              tooltip: backTooltip,
              enableHaptics: enableHaptics,
              onPressed: onBack ?? () => Navigator.maybePop(context),
            ),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// 48x48 icon button styled with [AppTokens], Material ripple, keyboard focus,
/// and accessibility semantics for use in [AppHeader] (back or trailing action).
class AppHeaderIconButton extends StatelessWidget {
  const AppHeaderIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconColor,
    this.enableHaptics = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? iconColor;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(12);

    Widget button = Semantics(
      button: true,
      enabled: onPressed != null,
      label: tooltip,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: radius,
            border: Border.all(color: t.outline, width: 1),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onPressed == null
                ? null
                : () {
                    if (enableHaptics) {
                      HapticFeedback.selectionClick();
                    }
                    onPressed!();
                  },
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Icon(
                  icon,
                  color: iconColor ?? t.textPrimary,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      // The Semantics label above already announces the tooltip text.
      button = Tooltip(
        message: tooltip!,
        excludeFromSemantics: true,
        child: button,
      );
    }

    return button;
  }
}
