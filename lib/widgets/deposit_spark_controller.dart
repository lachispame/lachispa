import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

/// Single spark particle rendered by [SparkPainter] on standard themes.
class SparkParticle {
  double x;
  double y;
  final double size;
  double speedX;
  double speedY;
  double life;
  final double decay;
  final double maxLife;

  SparkParticle(this.x, this.y, math.Random random)
      : size = (random.nextDouble() * 3 + 1.0), // 1-4px
        speedX = (random.nextDouble() - 0.5) * (2 + random.nextDouble() * 4),
        speedY = (random.nextDouble() - 0.5) * (2 + random.nextDouble() * 4),
        life = 100,
        maxLife = 100,
        decay = random.nextDouble() * 1.5 + 0.5;

  void update() {
    x += speedX;
    y += speedY;
    life -= decay;
    speedX *= 0.99;
    speedY *= 0.99;
  }

  bool get isAlive => life > 0;

  double get opacity {
    if (life <= 0) return 0.0;
    final normalizedLife = life / maxLife;
    return math.min(1.0, 1 - math.pow(1 - normalizedLife, 4).toDouble());
  }
}

/// Single emoji particle rendered in the Pizza Day theme.
class PizzaSparkParticle {
  double x;
  double y;
  double opacity;
  double vx;
  double vy;
  final double size;

  PizzaSparkParticle(this.x, this.y, math.Random rnd)
      : vx = (rnd.nextDouble() - 0.5) * 8,
        vy = -(rnd.nextDouble() * 5 + 3),
        opacity = 1.0,
        size = 22 + rnd.nextDouble() * 26;

  void update() {
    x += vx;
    y += vy;
    vy += 0.15; // gentle gravity
    vx *= 0.98;
    opacity -= 0.018;
  }

  bool get isAlive => opacity > 0.01;
}

/// Manages deposit celebration particle state and auto-stop timeout without
/// running any periodic timer while idle.
class DepositSparkController {
  final math.Random _random;
  final Duration maxDuration;

  final List<SparkParticle> particles = [];
  final List<PizzaSparkParticle> pizzaParticles = [];

  Timer? _hideTimer;
  bool _isActive = false;

  DepositSparkController({
    math.Random? random,
    this.maxDuration = const Duration(seconds: 3),
  }) : _random = random ?? math.Random();

  bool get isActive => _isActive;

  bool get hasParticles => particles.isNotEmpty || pizzaParticles.isNotEmpty;

  /// Spawns celebration particles and (re)starts the [maxDuration] auto-stop
  /// timer. If a previous celebration is still running, its hide timer is
  /// replaced so consecutive deposits are not cut short.
  void start({
    required Size screenSize,
    required bool isPizzaDay,
    VoidCallback? onTimeout,
  }) {
    final sparkCount = _random.nextInt(6) + 5;
    for (int spark = 0; spark < sparkCount; spark++) {
      final x = _random.nextDouble() * screenSize.width;
      final y = _random.nextDouble() * screenSize.height;

      if (isPizzaDay) {
        final pizzaCount = _random.nextInt(3) + 2;
        for (int i = 0; i < pizzaCount; i++) {
          pizzaParticles.add(PizzaSparkParticle(x, y, _random));
        }
      } else {
        final particleCount = _random.nextInt(31) + 20;
        for (int i = 0; i < particleCount; i++) {
          particles.add(SparkParticle(x, y, _random));
        }
      }
    }

    _isActive = true;
    _hideTimer?.cancel();
    _hideTimer = Timer(maxDuration, () {
      stop();
      onTimeout?.call();
    });
  }

  /// Advances active particles by one frame. Returns `true` if the animation
  /// should continue, or `false` once all particles have expired (stopping the
  /// controller and cancelling any pending timeout).
  bool tick() {
    if (!_isActive) return false;

    particles.removeWhere((particle) {
      particle.update();
      return !particle.isAlive;
    });
    pizzaParticles.removeWhere((particle) {
      particle.update();
      return !particle.isAlive;
    });

    if (!hasParticles) {
      stop();
      return false;
    }
    return true;
  }

  /// Immediately stops the celebration, clears particles, and cancels the
  /// pending auto-hide timer.
  void stop() {
    _hideTimer?.cancel();
    _hideTimer = null;
    particles.clear();
    pizzaParticles.clear();
    _isActive = false;
  }

  void dispose() {
    stop();
  }
}
