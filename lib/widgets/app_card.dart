import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// Shared surface card built with [AppTokens], Material + [InkWell] ripple,
/// keyboard focusability, accessibility [Semantics], and optional haptics.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 16,
    this.backgroundColor,
    this.borderColor,
    this.semanticLabel,
    this.enableHaptics = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final String? semanticLabel;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(borderRadius);
    final isInteractive = onTap != null || onLongPress != null;

    final decoration = BoxDecoration(
      color: backgroundColor ?? t.surface,
      borderRadius: radius,
      border: Border.all(color: borderColor ?? t.outline, width: 1),
    );

    if (!isInteractive) {
      return Container(
        padding: padding,
        decoration: decoration,
        child: child,
      );
    }

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap == null
                ? null
                : () {
                    if (enableHaptics) {
                      HapticFeedback.selectionClick();
                    }
                    onTap!();
                  },
            onLongPress: onLongPress,
            child: Padding(
              padding: padding,
              // An explicit label replaces the child's own text, so screen
              // readers do not announce both.
              child: semanticLabel != null
                  ? ExcludeSemantics(child: child)
                  : child,
            ),
          ),
        ),
      ),
    );
  }
}
