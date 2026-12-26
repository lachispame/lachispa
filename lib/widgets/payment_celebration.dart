import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';

/// "Paid" is the same green in every theme so it is recognized at a glance;
/// not a themable surface.
const Color kPaidGreen = Color(0xFF4ADE80);

/// Dark ink or white, whichever reads better on [background].
Color inkOn(Color background) {
  return background.computeLuminance() > 0.2
      ? Color.lerp(background, Colors.black, 0.8)!
      : Colors.white;
}

/// Whether the Pizza Day theme is active (pizza particles instead of sparks).
bool isPizzaDayTheme(BuildContext context) {
  try {
    return Provider.of<ThemeProvider?>(context, listen: false)?.current ==
        AppTheme.pizzaday;
  } on ProviderNotFoundException {
    return false;
  }
}

/// The fixed set of sparks used by the payment celebrations. Seeded, so every
/// burst looks the same.
List<Spark> buildSparkBurst() {
  final random = math.Random(7);
  const count = 26;
  return List<Spark>.generate(count, (i) {
    final angle = (i / count) * 2 * math.pi + (random.nextDouble() - 0.5) * 0.3;
    return Spark(
      angle: angle,
      distance: 78 + random.nextDouble() * 112,
      delay: random.nextDouble() * 0.18,
      size: 2.4 + random.nextDouble() * 2.0,
      isStreak: i.isEven,
      colorIndex: i % 4,
    );
  });
}

class Spark {
  const Spark({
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
class SparkBurstPainter extends CustomPainter {
  SparkBurstPainter({
    required this.sparks,
    required this.progress,
    required this.colors,
    required this.isPizzaDay,
  }) : super(repaint: progress);

  final List<Spark> sparks;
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
  bool shouldRepaint(covariant SparkBurstPainter oldDelegate) {
    return oldDelegate.isPizzaDay != isPizzaDay ||
        oldDelegate.colors.length != colors.length ||
        oldDelegate.colors.first != colors.first;
  }
}

/// Check mark drawn stroke by stroke.
class CheckPainter extends CustomPainter {
  CheckPainter({required this.progress, required this.color})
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
  bool shouldRepaint(covariant CheckPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
