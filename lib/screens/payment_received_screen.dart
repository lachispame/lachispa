import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../core/utils/sats_formatter.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_tokens.dart';
import '../widgets/payment_celebration.dart';

/// Full-screen confirmation shown when the invoice displayed on the Receive
/// screen is paid.
///
/// Deliberately unlike the sent-payment receipt: it keeps the themed
/// background, a green badge pops in the centre with sparks bursting out of
/// it, and the amount counts up as the hero of the screen.
class PaymentReceivedScreen extends StatefulWidget {
  const PaymentReceivedScreen({
    super.key,
    required this.amountSats,
    this.fiatEquivalent,
    this.description,
    this.timestamp,
    this.isPizzaDay,
    this.onDone,
  });

  final int amountSats;
  final String? fiatEquivalent;
  final String? description;
  final DateTime? timestamp;
  final bool? isPizzaDay;
  final VoidCallback? onDone;

  /// Shows the screen on top of the first route, removing everything in
  /// between (the Receive screen and any sheet open over it), so that Done
  /// returns to Home.
  static void show(
    NavigatorState navigator, {
    required int amountSats,
    String? fiatEquivalent,
    String? description,
    DateTime? timestamp,
  }) {
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => PaymentReceivedScreen(
          amountSats: amountSats,
          fiatEquivalent: fiatEquivalent,
          description: description,
          timestamp: timestamp,
        ),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  State<PaymentReceivedScreen> createState() => _PaymentReceivedScreenState();
}

class _PaymentReceivedScreenState extends State<PaymentReceivedScreen>
    with SingleTickerProviderStateMixin {
  static const double _badgeSize = 104;

  late final AnimationController _controller;
  late final Animation<double> _glow;
  late final Animation<double> _badgeScale;
  late final Animation<double> _checkDraw;
  late final Animation<double> _sparkProgress;
  late final Animation<double> _titleFade;
  late final Animation<double> _amountFade;
  late final Animation<int> _amountCount;
  late final Animation<double> _detailsFade;
  late final Animation<double> _doneFade;
  late final List<Spark> _sparks;

  bool _isPizzaDay = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    );

    Animation<double> interval(double begin, double end, Curve curve) {
      return CurvedAnimation(
        parent: _controller,
        curve: Interval(begin, end, curve: curve),
      );
    }

    _glow = interval(0.08, 0.36, Curves.easeOut);
    _badgeScale = interval(0.12, 0.36, Curves.easeOutBack);
    _checkDraw = interval(0.26, 0.43, Curves.easeOut);
    _sparkProgress = interval(0.28, 0.75, Curves.linear);
    _titleFade = interval(0.40, 0.55, Curves.easeOut);
    _amountFade = interval(0.44, 0.56, Curves.easeOut);
    _amountCount = IntTween(begin: 0, end: widget.amountSats)
        .animate(interval(0.46, 0.88, Curves.easeOutCubic));
    _detailsFade = interval(0.64, 0.82, Curves.easeOut);
    _doneFade = interval(0.78, 1.0, Curves.easeOut);

    _sparks = buildSparkBurst();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    _isPizzaDay = widget.isPizzaDay ?? isPizzaDayTheme(context);
    HapticFeedback.heavyImpact();

    // With "remove animations" enabled the final state is shown at once,
    // with the final amount and no count-up.
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  void _handleDone() {
    if (widget.onDone != null) {
      widget.onDone!();
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatTimestamp(DateTime dt) {
    return DateFormat('dd/MM/yyyy · HH:mm').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = AppLocalizations.of(context);
    final media = MediaQuery.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleDone();
        }
      },
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(gradient: t.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  // Everything but Done scrolls, so short screens and large
                  // text never overflow.
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  24,
                                  media.size.height < 500 ? 16 : 32,
                                  24,
                                  16,
                                ),
                                child: _buildContent(l, t),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: FadeTransition(
                        opacity: _doneFade,
                        child: _buildDoneButton(l, t),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(AppLocalizations l, AppTokens t) {
    final hasFiat =
        widget.fiatEquivalent != null && widget.fiatEquivalent!.isNotEmpty;
    final description = widget.description?.trim() ?? '';
    final timestamp = widget.timestamp ?? DateTime.now();
    final badgeInk = inkOn(kPaidGreen);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _badgeSize,
          height: _badgeSize,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Soft glow behind the badge; larger than the badge on purpose.
              Positioned(
                left: -78,
                top: -78,
                right: -78,
                bottom: -78,
                child: IgnorePointer(
                  child: FadeTransition(
                    opacity: _glow,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            kPaidGreen.withValues(alpha: 0.38),
                            kPaidGreen.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const ValueKey('payment-received-sparks'),
                    painter: SparkBurstPainter(
                      sparks: _sparks,
                      progress: _sparkProgress,
                      colors: [
                        kPaidGreen,
                        t.accentBright,
                        Color.lerp(kPaidGreen, Colors.black, 0.25)!,
                        t.accentSolid,
                      ],
                      isPizzaDay: _isPizzaDay,
                    ),
                  ),
                ),
              ),
              ScaleTransition(
                scale: _badgeScale,
                child: DecoratedBox(
                  key: const ValueKey('payment-received-badge'),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: kPaidGreen,
                  ),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: CheckPainter(
                      progress: _checkDraw,
                      color: badgeInk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        FadeTransition(
          opacity: _titleFade,
          child: Text(
            l.payment_received_title,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: t.textPrimary,
              height: 1.15,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 14),
        FadeTransition(
          opacity: _amountFade,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedBuilder(
              animation: _amountCount,
              builder: (context, _) {
                return Text.rich(
                  TextSpan(
                    text: '+${SatsFormatter.format(_amountCount.value)}',
                    children: const [
                      TextSpan(
                        text: ' sats',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                  key: const ValueKey('payment-received-amount'),
                  style: TextStyle(
                    fontSize: 60,
                    fontWeight: FontWeight.w800,
                    color: t.textPrimary,
                    letterSpacing: -1.5,
                    height: 1.1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                );
              },
            ),
          ),
        ),
        FadeTransition(
          opacity: _detailsFade,
          child: Column(
            children: [
              if (hasFiat) ...[
                const SizedBox(height: 4),
                Text(
                  widget.fiatEquivalent!,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: t.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 28),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (description.isNotEmpty) ...[
                      Expanded(
                        child: _buildCell(t, l.description_label, description),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: _buildCell(
                        t,
                        l.payment_result_time_label,
                        _formatTimestamp(timestamp),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCell(AppTokens t, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: t.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
              height: 1.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDoneButton(AppLocalizations l, AppTokens t) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _handleDone,
        style: ElevatedButton.styleFrom(
          backgroundColor: t.accentSolid,
          foregroundColor: t.accentForeground,
          elevation: 6,
          shadowColor: t.ctaShadow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          l.payment_result_done_button,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: t.accentForeground,
          ),
        ),
      ),
    );
  }
}
