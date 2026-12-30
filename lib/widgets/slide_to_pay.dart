import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_tokens.dart';

/// Horizontal slide-to-confirm control for irreversible Lightning payments.
///
/// Renders a draggable slider on mobile layouts and falls back to a standard
/// accessible button when [useButtonFallback] is true (e.g. wide/desktop).
/// Screen readers can always activate the control via its [Semantics] `onTap`
/// action without dragging.
///
/// The slider confirms only when the thumb is released past [threshold], so
/// the user can still back out by dragging the thumb back before lifting the
/// finger.
class SlideToPay extends StatefulWidget {
  const SlideToPay({
    super.key,
    required this.label,
    required this.processingLabel,
    required this.onConfirm,
    this.disabledLabel,
    this.isLoading = false,
    this.isDisabled = false,
    this.useButtonFallback = false,
    this.height = 60,
    this.threshold = 0.85,
  });

  final String label;
  final String processingLabel;
  final String? disabledLabel;
  final Future<void> Function() onConfirm;
  final bool isLoading;
  final bool isDisabled;
  final bool useButtonFallback;
  final double height;
  final double threshold;

  @override
  State<SlideToPay> createState() => _SlideToPayState();
}

class _SlideToPayState extends State<SlideToPay>
    with SingleTickerProviderStateMixin {
  static const double _padding = 4;

  late final AnimationController _resetController;
  Animation<double>? _resetAnimation;

  double _progress = 0.0;
  bool _triggered = false;
  bool _isResetting = false;
  bool _isFocused = false;
  // Set when the system cancels the pointer; a cancelled drag never confirms.
  bool _pointerCancelled = false;

  bool get _isInteractive =>
      !widget.isDisabled && !widget.isLoading && !_triggered && !_isResetting;

  @override
  void initState() {
    super.initState();
    _resetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )
      ..addListener(() {
        if (_resetAnimation != null) {
          setState(() {
            _progress = _resetAnimation!.value;
          });
        }
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _isResetting) {
          setState(() {
            _progress = 0.0;
            _isResetting = false;
          });
        }
      });
  }

  @override
  void didUpdateWidget(covariant SlideToPay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When an in-flight payment finishes without popping (e.g. failed payment),
    // smoothly return the thumb to the start so the user can retry.
    if (oldWidget.isLoading && !widget.isLoading) {
      _startFailureReset();
    } else if (!widget.isLoading && _triggered && widget.isDisabled) {
      _startFailureReset();
    } else if (!_triggered &&
        _progress > 0.0 &&
        !_resetController.isAnimating &&
        (widget.isDisabled || widget.isLoading)) {
      // The control stopped being interactive mid-drag (e.g. the invoice
      // expired): the drag callbacks are gone, so return the thumb ourselves.
      _animateReset();
    }
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _startFailureReset() {
    if (_progress == 0.0) {
      if (_triggered || _isResetting) {
        setState(() {
          _triggered = false;
          _isResetting = false;
        });
      }
      return;
    }
    setState(() {
      _triggered = false;
      _isResetting = true;
    });
    _animateReset();
  }

  void _animateReset() {
    if (_progress == 0.0) return;
    _resetController.stop();
    _resetAnimation = Tween<double>(begin: _progress, end: 0.0).animate(
      CurvedAnimation(parent: _resetController, curve: Curves.easeOutCubic),
    );
    _resetController.forward(from: 0.0);
  }

  void _onConfirmCompleted() {
    if (!mounted) return;
    // If parent is not showing a loading state (e.g. synchronous validation
    // error or invoice expired after last build), release the lock now.
    if (!widget.isLoading && _triggered) {
      _startFailureReset();
    }
  }

  void _completeTrigger() {
    if (!_isInteractive) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _progress = 1.0;
      _triggered = true;
    });
    unawaited(_runConfirm());
  }

  Future<void> _runConfirm() async {
    try {
      await widget.onConfirm();
    } catch (error, stack) {
      // The caller owns user-facing error handling; report instead of leaving
      // an unhandled async error, and never keep the control locked.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'slide_to_pay',
          context: ErrorDescription('while running SlideToPay.onConfirm'),
        ),
      );
    } finally {
      _onConfirmCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (widget.useButtonFallback) {
      return _buildButtonFallback(t);
    }

    return _buildSlider(t);
  }

  Widget _buildButtonFallback(AppTokens t) {
    final active = _isInteractive;
    final isLockedLoading = widget.isLoading || _triggered;
    // A disabled ElevatedButton ignores backgroundColor, so the in-flight
    // state needs explicit disabled colors to keep the processing row legible.
    final accented = active || isLockedLoading;
    final buttonLabel =
        widget.isDisabled ? (widget.disabledLabel ?? widget.label) : widget.label;

    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: ElevatedButton(
        onPressed: active ? _completeTrigger : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: t.accentSolid,
          foregroundColor: t.accentForeground,
          disabledBackgroundColor: accented ? t.accentSolid : t.surface,
          disabledForegroundColor: accented
              ? t.accentForeground
              : t.textPrimary.withValues(alpha: 0.4),
          elevation: active ? 6 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: accented ? t.accentSolid : t.outline,
              width: 1,
            ),
          ),
          shadowColor: active
              ? t.accentSolid.withValues(alpha: 0.3)
              : Colors.transparent,
        ),
        child: isLockedLoading
            ? _buildProcessingRow(t)
            : Text(
                buttonLabel,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: active
                      ? t.accentForeground
                      : t.textPrimary.withValues(alpha: 0.4),
                ),
                textAlign: TextAlign.center,
              ),
      ),
    );
  }

  Widget _buildSlider(AppTokens t) {
    final radius = BorderRadius.circular(widget.height / 2);
    final thumbSize = widget.height - (_padding * 2);
    final isLockedLoading = widget.isLoading || _triggered;
    final displayText =
        widget.isDisabled ? (widget.disabledLabel ?? widget.label) : widget.label;

    return Semantics(
      button: true,
      enabled: _isInteractive,
      excludeSemantics: true,
      label: isLockedLoading ? widget.processingLabel : displayText,
      onTap: _isInteractive ? _completeTrigger : null,
      child: FocusableActionDetector(
        enabled: _isInteractive,
        onShowFocusHighlight: (focused) {
          if (_isFocused != focused) {
            setState(() => _isFocused = focused);
          }
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _completeTrigger();
              return null;
            },
          ),
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final trackWidth = constraints.maxWidth;
            final maxTravel = (trackWidth - thumbSize - (_padding * 2))
                .clamp(1.0, double.infinity);
            final thumbOffset = _padding + (_progress * maxTravel);
            final fillWidth =
                isLockedLoading ? trackWidth : (thumbOffset + thumbSize + _padding);
            final labelOpacity =
                isLockedLoading ? 0.0 : (1.0 - (_progress * 1.4)).clamp(0.0, 1.0);
            final showFocusRing = _isFocused && _isInteractive;

            // An accepted drag reports a system pointer cancel through
            // onHorizontalDragEnd, so track the raw cancel to tell it apart
            // from a real release.
            return Listener(
              onPointerDown: (_) => _pointerCancelled = false,
              onPointerCancel: (_) => _pointerCancelled = true,
              child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _isInteractive
                  ? (_) {
                      _resetController.stop();
                      HapticFeedback.selectionClick();
                    }
                  : null,
              onHorizontalDragUpdate: _isInteractive
                  ? (details) {
                      final next =
                          (_progress + (details.delta.dx / maxTravel)).clamp(0.0, 1.0);
                      // Only move the thumb here: the payment is confirmed
                      // on release, so dragging back still cancels it.
                      setState(() {
                        _progress = next;
                      });
                    }
                  : null,
              onHorizontalDragEnd: _isInteractive
                  ? (_) {
                      if (!_pointerCancelled &&
                          _progress >= widget.threshold) {
                        _completeTrigger();
                      } else {
                        _animateReset();
                      }
                    }
                  : null,
              onHorizontalDragCancel: _isInteractive ? _animateReset : null,
              child: Container(
                width: double.infinity,
                height: widget.height,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: radius,
                  border: Border.all(
                    color: widget.isDisabled
                        ? t.outline
                        : (showFocusRing
                            ? t.accentSolid
                            : t.accentSolid.withValues(alpha: 0.45)),
                    width: showFocusRing ? 2.5 : 1.2,
                  ),
                  boxShadow: showFocusRing
                      ? [
                          BoxShadow(
                            color: t.accentSolid.withValues(alpha: 0.45),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Progressive accent fill behind the thumb
                    if (!widget.isDisabled || isLockedLoading)
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: fillWidth.clamp(0.0, trackWidth),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: t.accentGradient,
                            borderRadius: radius,
                          ),
                        ),
                      ),

                    // Track label (fades out as user drags)
                    if (!isLockedLoading)
                      Opacity(
                        opacity: labelOpacity,
                        child: Padding(
                          // Only the thumb side needs the wide inset; long
                          // locales scale down instead of being cut off.
                          padding: EdgeInsets.only(
                            left: thumbSize + 12,
                            right: 20,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              displayText,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: widget.isDisabled
                                    ? t.textPrimary.withValues(alpha: 0.4)
                                    : t.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),

                    // In-flight loading state
                    if (isLockedLoading) _buildProcessingRow(t),

                    // Draggable thumb
                    if (!isLockedLoading)
                      Positioned(
                        left: thumbOffset,
                        top: _padding,
                        child: Container(
                          width: thumbSize,
                          height: thumbSize,
                          decoration: BoxDecoration(
                            color: widget.isDisabled
                                ? t.surface
                                : t.accentForeground,
                            shape: BoxShape.circle,
                            boxShadow: widget.isDisabled
                                ? null
                                : [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                          ),
                          child: Icon(
                            widget.isDisabled
                                ? Icons.block
                                : Icons.arrow_forward_rounded,
                            color: widget.isDisabled
                                ? t.textPrimary.withValues(alpha: 0.4)
                                : t.accentSolid,
                            size: 24,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildProcessingRow(AppTokens t) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            valueColor: AlwaysStoppedAnimation<Color>(t.accentForeground),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          widget.processingLabel,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: t.accentForeground,
          ),
        ),
      ],
    );
  }
}
