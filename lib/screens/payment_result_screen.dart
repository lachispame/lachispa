import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../core/utils/sats_formatter.dart';
import '../l10n/generated/app_localizations.dart';
import '../providers/theme_provider.dart';
import '../theme/app_tokens.dart';

enum PaymentResultStatus {
  completed,
  pending;

  /// Maps the `status` field of an LNbits payment response.
  ///
  /// Only an explicit success value celebrates. LNbits 1.x reports `success`
  /// (`PaymentState`, verified against v1.7.1); `complete`, `settled` and
  /// `paid` are kept for older servers. `failed` returns `null` so the caller
  /// reports an error, and anything unrecognized is treated as still pending
  /// rather than claimed as paid.
  static PaymentResultStatus? fromLnbits(Object? rawStatus) {
    final status = rawStatus?.toString().trim().toLowerCase();
    switch (status) {
      case 'success':
      case 'complete':
      case 'completed':
      case 'settled':
      case 'paid':
        return PaymentResultStatus.completed;
      case 'failed':
        return null;
      default:
        return PaymentResultStatus.pending;
    }
  }
}

/// Receipt-style confirmation shown after sending a Lightning payment.
///
/// A status band drops from the top (success green with a drawn check and a
/// short spark burst, or calm warning amber with a clock for pending
/// payments) and a paper receipt with the payment details prints out from
/// under it.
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
    with SingleTickerProviderStateMixin {
  // "Paid" is the same green in every theme so it is recognized at a
  // glance; not a themable surface.
  static const Color _paidGreen = Color(0xFF4ADE80);

  // The receipt is paper in every theme; not a themable surface.
  static const Color _paper = Color(0xFFFAF8F2);
  static const Color _paperInk = Color(0xFF16181D);
  static const Color _paperInkMuted = Color(0xFF5E6168);
  static const Color _paperRule = Color(0xFFB9B6AD);

  // Fractions of the entrance timeline at which the receipt "prints" a tick.
  static const List<double> _printTicks = [0.48, 0.60, 0.72];

  late final AnimationController _controller;
  late final Animation<Offset> _bandSlide;
  late final Animation<double> _badgeScale;
  late final Animation<double> _checkDraw;
  late final Animation<double> _titleFade;
  late final Animation<double> _sparkProgress;
  late final Animation<Offset> _receiptSlide;
  late final Animation<double> _doneFade;
  late final List<_Spark> _sparks;

  bool _isPizzaDay = false;
  bool _started = false;
  int _nextPrintTick = 0;

  bool get _isCompleted => widget.status == PaymentResultStatus.completed;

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

    _bandSlide = Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero)
        .animate(interval(0.0, 0.22, Curves.easeOutCubic));
    _badgeScale = interval(0.17, 0.38, Curves.easeOutBack);
    _checkDraw = interval(0.26, 0.43, Curves.easeOut);
    _titleFade = interval(0.28, 0.45, Curves.easeOut);
    _sparkProgress = interval(0.30, 0.75, Curves.linear);
    _receiptSlide = Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero)
        .animate(interval(0.38, 0.86, Curves.easeOutCubic));
    _doneFade = interval(0.80, 1.0, Curves.easeOut);

    _sparks = _buildSparks();
    _controller.addListener(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    _isPizzaDay = widget.isPizzaDay ?? _detectPizzaDay(context);

    if (_isCompleted) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.mediumImpact();
    }

    // With "remove animations" enabled the receipt is shown already printed.
    if (MediaQuery.of(context).disableAnimations) {
      _nextPrintTick = _printTicks.length;
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  void _onTick() {
    if (!_isCompleted) return;
    while (_nextPrintTick < _printTicks.length &&
        _controller.value >= _printTicks[_nextPrintTick]) {
      _nextPrintTick++;
      HapticFeedback.selectionClick();
    }
  }

  List<_Spark> _buildSparks() {
    final random = math.Random(7);
    const count = 26;
    return List<_Spark>.generate(count, (i) {
      final angle =
          (i / count) * 2 * math.pi + (random.nextDouble() - 0.5) * 0.3;
      return _Spark(
        angle: angle,
        distance: 78 + random.nextDouble() * 112,
        delay: random.nextDouble() * 0.18,
        size: 2.4 + random.nextDouble() * 2.0,
        isStreak: i.isEven,
        colorIndex: i % 4,
      );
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

  String _formatFee(int feeMsat) {
    final absMsat = feeMsat.abs();
    if (absMsat % 1000 == 0) {
      return SatsFormatter.formatWithUnit(absMsat ~/ 1000);
    }
    return '${(absMsat / 1000).toStringAsFixed(3)} sats';
  }

  String _formatTimestamp(DateTime dt) {
    return DateFormat('dd/MM/yyyy · HH:mm').format(dt.toLocal());
  }

  String _truncateDestination(String value) {
    if (value.length <= 24) return value;
    return '${value.substring(0, 12)}...${value.substring(value.length - 8)}';
  }

  /// Dark ink or white, whichever reads better on [background].
  Color _inkOn(Color background) {
    return background.computeLuminance() > 0.2
        ? Color.lerp(background, Colors.black, 0.8)!
        : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = AppLocalizations.of(context);
    final media = MediaQuery.of(context);

    final bandColor = _isCompleted ? _paidGreen : t.statusWarning;
    final bandInk = _inkOn(bandColor);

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
          child: Column(
            children: [
              Expanded(
                // The band scrolls with the receipt so short screens and
                // large text never overflow; only Done stays pinned.
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      SlideTransition(
                        position: _bandSlide,
                        child: _buildBand(l, media, bandColor, bandInk, t),
                      ),
                      // The clip starts at the band's lower edge, so the
                      // receipt appears to print out of it.
                      ClipRect(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: SlideTransition(
                                position: _receiptSlide,
                                child: _buildReceipt(l, t),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBand(
    AppLocalizations l,
    MediaQueryData media,
    Color bandColor,
    Color bandInk,
    AppTokens t,
  ) {
    final title = _isCompleted
        ? l.payment_result_completed_title
        : l.payment_result_pending_title;
    final subtitle = _isCompleted
        ? l.payment_result_completed_subtitle
        : l.payment_result_pending_subtitle;

    return Container(
      key: const ValueKey('payment-result-band'),
      width: double.infinity,
      constraints: BoxConstraints(minHeight: media.size.height * 0.36),
      decoration: BoxDecoration(
        color: bandColor,
        // Darker lip: the slot the receipt comes out of.
        border: Border(
          bottom: BorderSide(
            color: Color.lerp(bandColor, Colors.black, 0.45)!,
            width: 6,
          ),
        ),
      ),
      padding: EdgeInsets.fromLTRB(24, media.padding.top + 20, 24, 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 88,
            height: 88,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (_isCompleted)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        key: const ValueKey('payment-result-sparks'),
                        painter: _SparkBurstPainter(
                          sparks: _sparks,
                          progress: _sparkProgress,
                          colors: [
                            bandInk,
                            Colors.white,
                            t.accentBright,
                            bandColor,
                          ],
                          isPizzaDay: _isPizzaDay,
                        ),
                      ),
                    ),
                  ),
                ScaleTransition(
                  scale: _badgeScale,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: bandInk, width: 5),
                    ),
                    child: _isCompleted
                        ? CustomPaint(
                            size: Size.infinite,
                            painter: _CheckPainter(
                              progress: _checkDraw,
                              color: bandInk,
                            ),
                          )
                        : Center(
                            child: Icon(
                              Icons.schedule_rounded,
                              color: bandInk,
                              size: 48,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FadeTransition(
            opacity: _titleFade,
            child: Column(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: bandInk,
                    height: 1.15,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: bandInk,
                    height: 1.35,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceipt(AppLocalizations l, AppTokens t) {
    final hasFiat =
        widget.fiatEquivalent != null && widget.fiatEquivalent!.isNotEmpty;
    final description = widget.description?.trim() ?? '';
    final destination = widget.destination?.trim() ?? '';
    final timestamp = widget.timestamp ?? DateTime.now();

    return PhysicalShape(
      key: const ValueKey('payment-result-receipt'),
      clipper: const _ReceiptClipper(),
      color: _paper,
      elevation: 8,
      shadowColor: Colors.black,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
        child: Column(
          children: [
            if (_isCompleted) ...[
              Text(
                l.payment_result_receipt_caption.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                  color: _paperInkMuted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
            ],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                SatsFormatter.formatWithUnit(widget.amountSats),
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: _paperInk,
                  letterSpacing: -0.5,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (hasFiat) ...[
              const SizedBox(height: 4),
              Text(
                widget.fiatEquivalent!,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _paperInkMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 18),
            const SizedBox(
              width: double.infinity,
              height: 2,
              child: CustomPaint(
                painter: _DashPainter(color: _paperRule, dash: 7, gap: 5),
              ),
            ),
            const SizedBox(height: 16),
            if (description.isNotEmpty)
              _buildReceiptRow(l.description_label, description),
            if (destination.isNotEmpty)
              _buildReceiptRow(
                l.payment_result_destination_label,
                _truncateDestination(destination),
              ),
            if (widget.feeMsat != null)
              _buildReceiptRow(
                l.payment_result_fee_label,
                _formatFee(widget.feeMsat!),
              ),
            _buildReceiptRow(
              l.payment_result_time_label,
              _formatTimestamp(timestamp),
              isLast: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceiptRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.44 - 16,
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _paperInkMuted,
                    height: 1.3,
                  ),
                ),
              ),
              // Dotted leader between label and value, like a printed ticket.
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(6, 13, 6, 0),
                  child: SizedBox(
                    height: 2,
                    child: CustomPaint(
                      painter: _DashPainter(color: _paperRule, dash: 2, gap: 4),
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.56,
                ),
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _paperInk,
                    height: 1.3,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          );
        },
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

class _Spark {
  const _Spark({
    required this.angle,
    required this.distance,
    required this.delay,
    required this.size,
    required this.isStreak,
    required this.colorIndex,
  });

  final double angle;
  final double distance;
  final double delay;
  final double size;
  final bool isStreak;
  final int colorIndex;
}

/// One-shot burst of sparks flying radially out of the check badge. Paints
/// outside its own bounds on purpose; it is sized to the badge so its centre
/// is the burst origin.
class _SparkBurstPainter extends CustomPainter {
  _SparkBurstPainter({
    required this.sparks,
    required this.progress,
    required this.colors,
    required this.isPizzaDay,
  }) : super(repaint: progress);

  final List<_Spark> sparks;
  final Animation<double> progress;
  final List<Color> colors;
  final bool isPizzaDay;

  @override
  void paint(Canvas canvas, Size size) {
    final value = progress.value;
    if (value <= 0 || value >= 1) return;

    final center = size.center(Offset.zero);
    for (var i = 0; i < sparks.length; i++) {
      final spark = sparks[i];
      // Pizza Day flies fewer, larger particles.
      if (isPizzaDay && i % 3 != 0) continue;

      final local = ((value - spark.delay) / (1 - spark.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;

      final eased = Curves.easeOutCubic.transform(local);
      final alpha = local < 0.55 ? 1.0 : 1.0 - (local - 0.55) / 0.45;
      if (alpha <= 0) continue;

      final direction = Offset(math.cos(spark.angle), math.sin(spark.angle));
      final travel = spark.distance * (0.3 + 0.7 * eased);
      final position = center + direction * travel;

      if (isPizzaDay) {
        _paintPizza(canvas, position, spark.size * 7, alpha);
        continue;
      }

      final paint = Paint()
        ..color = colors[spark.colorIndex % colors.length]
            .withValues(alpha: alpha)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = spark.size;

      if (spark.isStreak) {
        final tail = position - direction * (spark.size * 4.5 * (1 - local * 0.6));
        canvas.drawLine(tail, position, paint);
      } else {
        canvas.drawCircle(position, spark.size, paint);
      }
    }
  }

  void _paintPizza(Canvas canvas, Offset position, double size, double alpha) {
    final painter = TextPainter(
      text: TextSpan(text: '🍕', style: TextStyle(fontSize: size)),
      textDirection: TextDirection.ltr,
    )..layout();
    final origin = position - Offset(painter.width / 2, painter.height / 2);
    canvas.saveLayer(
      origin & painter.size,
      Paint()..color = Colors.white.withValues(alpha: alpha),
    );
    painter.paint(canvas, origin);
    canvas.restore();
    painter.dispose();
  }

  @override
  bool shouldRepaint(covariant _SparkBurstPainter oldDelegate) {
    return oldDelegate.isPizzaDay != isPizzaDay ||
        oldDelegate.colors.length != colors.length ||
        oldDelegate.colors.first != colors.first;
  }
}

/// Check mark drawn stroke by stroke.
class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress, required this.color})
      : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final value = progress.value;
    if (value <= 0) return;

    final path = Path()
      ..moveTo(size.width * 0.27, size.height * 0.53)
      ..lineTo(size.width * 0.43, size.height * 0.68)
      ..lineTo(size.width * 0.73, size.height * 0.36);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * value), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Horizontal dashed or dotted rule.
class _DashPainter extends CustomPainter {
  const _DashPainter({
    required this.color,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + dash, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.dash != dash ||
        oldDelegate.gap != gap;
  }
}

/// Receipt outline: straight top (it comes out of the band) and a torn
/// zigzag bottom edge.
class _ReceiptClipper extends CustomClipper<Path> {
  const _ReceiptClipper();

  static const double _toothWidth = 16;
  static const double _toothHeight = 9;

  @override
  Path getClip(Size size) {
    final teeth = math.max(1, (size.width / _toothWidth).round());
    final step = size.width / teeth;
    final baseline = size.height - _toothHeight;

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, baseline);
    for (var i = 0; i < teeth; i++) {
      final right = size.width - i * step;
      path
        ..lineTo(right - step / 2, size.height)
        ..lineTo(right - step, baseline);
    }
    return path..close();
  }

  @override
  bool shouldReclip(covariant _ReceiptClipper oldClipper) => false;
}
