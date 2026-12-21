import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/generated/app_localizations.dart';
import '../providers/theme_provider.dart';
import '../theme/app_tokens.dart';
import 'deposit_spark_controller.dart';

enum PaymentResultStatus { completed, pending }

/// Dedicated confirmation screen shown after sending a Lightning payment.
///
/// Displays a celebratory state with a bounded particle burst (sparks or
/// Pizza Day 🍕 particles) for [PaymentResultStatus.completed], or a calm
/// warning state without particles for [PaymentResultStatus.pending].
class PaymentResultScreen extends StatefulWidget {
  const PaymentResultScreen({
    super.key,
    required this.status,
    required this.amountSats,
    this.fiatEquivalent,
    this.description,
    this.destination,
    this.feeMsat,
    this.timestamp,
    this.isPizzaDay,
    this.onDone,
  });

  final PaymentResultStatus status;
  final int amountSats;
  final String? fiatEquivalent;
  final String? description;
  final String? destination;
  final int? feeMsat;
  final DateTime? timestamp;
  final bool? isPizzaDay;
  final VoidCallback? onDone;

  @override
  State<PaymentResultScreen> createState() => _PaymentResultScreenState();
}

class _PaymentResultScreenState extends State<PaymentResultScreen>
    with TickerProviderStateMixin {
  late final AnimationController _badgeController;
  late final Animation<double> _badgeScale;
  late final Ticker _sparkTicker;
  final DepositSparkController _sparkController = DepositSparkController(
    maxDuration: const Duration(milliseconds: 2200),
  );

  bool _showSparks = false;
  bool _isPizzaDay = false;
  bool _celebrationStarted = false;
  Duration _lastSparkElapsed = Duration.zero;

  bool get _isCompleted => widget.status == PaymentResultStatus.completed;

  @override
  void initState() {
    super.initState();

    _badgeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _badgeScale = CurvedAnimation(
      parent: _badgeController,
      curve: Curves.easeOutBack,
    );
    _sparkTicker = createTicker(_onSparkTick);

    _badgeController.forward();

    if (_isCompleted) {
      HapticFeedback.heavyImpact();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _startCelebration();
        }
      });
    } else {
      HapticFeedback.mediumImpact();
    }
  }

  void _startCelebration() {
    if (_celebrationStarted || !_isCompleted || !mounted) return;
    _celebrationStarted = true;

    _isPizzaDay = widget.isPizzaDay ?? _detectPizzaDay(context);
    final size = MediaQuery.of(context).size;

    _sparkController.start(
      screenSize: size,
      isPizzaDay: _isPizzaDay,
      onTimeout: _stopSparks,
    );

    if (!_sparkTicker.isActive) {
      _lastSparkElapsed = Duration.zero;
      _sparkTicker.start();
    }

    setState(() {
      _showSparks = true;
    });
  }

  bool _detectPizzaDay(BuildContext context) {
    try {
      return Provider.of<ThemeProvider?>(context, listen: false)?.current ==
          AppTheme.pizzaday;
    } on ProviderNotFoundException {
      return false;
    }
  }

  void _onSparkTick(Duration elapsed) {
    final dt = elapsed - _lastSparkElapsed;
    _lastSparkElapsed = elapsed;
    if (!_sparkController.tick(dt)) {
      _stopSparks();
    }
  }

  void _stopSparks() {
    if (_sparkTicker.isActive) {
      _sparkTicker.stop();
    }
    _sparkController.stop();
    if (mounted && _showSparks) {
      setState(() {
        _showSparks = false;
      });
    }
  }

  void _handleDone() {
    _stopSparks();
    if (widget.onDone != null) {
      widget.onDone!();
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void dispose() {
    _sparkTicker.dispose();
    _sparkController.dispose();
    _badgeController.dispose();
    super.dispose();
  }

  String _formatFee(int feeMsat) {
    final absMsat = feeMsat.abs();
    if (absMsat == 0) return '0 sats';
    if (absMsat % 1000 == 0) {
      return '${absMsat ~/ 1000} sats';
    }
    return '${(absMsat / 1000).toStringAsFixed(2)} sats';
  }

  String _formatTimestamp(DateTime dt) {
    return DateFormat('dd/MM/yyyy · HH:mm').format(dt.toLocal());
  }

  String _truncateDestination(String value) {
    if (value.length <= 24) return value;
    return '${value.substring(0, 12)}...${value.substring(value.length - 8)}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = AppLocalizations.of(context);
    final effectiveTimestamp = widget.timestamp ?? DateTime.now();

    final badgeColor = _isCompleted ? t.statusHealthy : t.statusWarning;
    final title = _isCompleted
        ? l.payment_result_completed_title
        : l.payment_result_pending_title;
    final subtitle = _isCompleted
        ? l.payment_result_completed_subtitle
        : l.payment_result_pending_subtitle;

    final hasDescription =
        widget.description != null && widget.description!.trim().isNotEmpty;
    final hasDestination =
        widget.destination != null && widget.destination!.trim().isNotEmpty;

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
          child: Stack(
            children: [
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isMobile = constraints.maxWidth < 768;
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 24.0 : 32.0,
                            vertical: 24.0,
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Column(
                                    children: [
                                      SizedBox(height: isMobile ? 28 : 40),

                                      // Animated status badge
                                      ScaleTransition(
                                        scale: _badgeScale,
                                        child: Container(
                                          width: 96,
                                          height: 96,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: badgeColor,
                                            boxShadow: [
                                              BoxShadow(
                                                color: badgeColor
                                                    .withValues(alpha: 0.35),
                                                blurRadius: 24,
                                                spreadRadius: 4,
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            _isCompleted
                                                ? Icons.check_rounded
                                                : Icons.schedule_rounded,
                                            color: Colors.white,
                                            size: 52,
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 24),

                                      Text(
                                        title,
                                        style: TextStyle(
                                          fontSize: isMobile ? 28 : 32,
                                          fontWeight: FontWeight.w700,
                                          color: t.textPrimary,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),

                                      const SizedBox(height: 8),

                                      Text(
                                        subtitle,
                                        style: TextStyle(
                                          fontSize: 15,
                                          color: t.textSecondary,
                                          height: 1.4,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),

                                      const SizedBox(height: 28),

                                      // Summary card
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(24),
                                        decoration: BoxDecoration(
                                          color: t.surface,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: t.outline,
                                            width: 1,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.1),
                                              blurRadius: 20,
                                              offset: const Offset(0, 8),
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              '${widget.amountSats} sats',
                                              style: TextStyle(
                                                fontSize: 32,
                                                fontWeight: FontWeight.w700,
                                                color: t.textPrimary,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                            if (widget.fiatEquivalent != null &&
                                                widget.fiatEquivalent!
                                                    .isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Text(
                                                widget.fiatEquivalent!,
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w500,
                                                  color: t.textSecondary,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ],
                                            const SizedBox(height: 20),
                                            Divider(
                                              color: t.outline,
                                              height: 1,
                                            ),
                                            const SizedBox(height: 16),
                                            if (hasDescription) ...[
                                              _buildSummaryRow(
                                                t,
                                                l.description_label,
                                                widget.description!.trim(),
                                              ),
                                              const SizedBox(height: 12),
                                            ],
                                            if (hasDestination) ...[
                                              _buildSummaryRow(
                                                t,
                                                l.payment_result_destination_label,
                                                _truncateDestination(
                                                  widget.destination!.trim(),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                            ],
                                            if (widget.feeMsat != null) ...[
                                              _buildSummaryRow(
                                                t,
                                                l.payment_result_fee_label,
                                                _formatFee(widget.feeMsat!),
                                              ),
                                              const SizedBox(height: 12),
                                            ],
                                            _buildSummaryRow(
                                              t,
                                              l.payment_result_time_label,
                                              _formatTimestamp(
                                                effectiveTimestamp,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Explicit Done CTA
                              SizedBox(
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
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bounded celebratory particle burst (completed payments only)
              if (_showSparks && !_isPizzaDay)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      key: const ValueKey('payment-result-sparks'),
                      painter: _ResultSparkPainter(
                        _sparkController.particles,
                        primaryColor: t.accentBright,
                        secondaryColor: t.accentSolid,
                        repaint: _sparkController,
                      ),
                      size: Size.infinite,
                      willChange: true,
                    ),
                  ),
                ),
              if (_showSparks && _isPizzaDay)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      key: const ValueKey('payment-result-pizza-sparks'),
                      animation: _sparkController,
                      builder: (context, _) {
                        return Stack(
                          children: _sparkController.pizzaParticles
                              .map(
                                (p) => Positioned(
                                  left: p.x - p.size / 2,
                                  top: p.y - p.size / 2,
                                  child: Opacity(
                                    opacity: p.opacity.clamp(0.0, 1.0),
                                    child: Text(
                                      '🍕',
                                      style: TextStyle(fontSize: p.size),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(AppTokens t, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: t.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: t.textPrimary,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

class _ResultSparkPainter extends CustomPainter {
  _ResultSparkPainter(
    this.particles, {
    required this.primaryColor,
    required this.secondaryColor,
    super.repaint,
  });

  final List<SparkParticle> particles;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    for (final particle in particles) {
      final alpha = particle.opacity;
      if (alpha <= 0) continue;

      final center = Offset(particle.x, particle.y);
      final scaledSize = particle.size;

      final outerGlow = Paint()
        ..color = primaryColor.withValues(alpha: alpha * 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
      canvas.drawCircle(center, scaledSize * 2, outerGlow);

      final innerGlow = Paint()
        ..color = secondaryColor.withValues(alpha: alpha * 0.75)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
      canvas.drawCircle(center, scaledSize * 1.4, innerGlow);

      final core = Paint()..color = primaryColor.withValues(alpha: alpha * 0.9);
      canvas.drawCircle(center, scaledSize, core);
    }
  }

  @override
  bool shouldRepaint(covariant _ResultSparkPainter oldDelegate) => false;
}
