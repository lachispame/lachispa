import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/screens/deposit_spark_controller.dart';

void main() {
  group('DepositSparkController', () {
    test('starts idle and tick() is a no-op while inactive', () {
      final controller = DepositSparkController(random: math.Random(42));
      addTearDown(controller.dispose);

      expect(controller.isActive, isFalse);
      expect(controller.hasParticles, isFalse);
      expect(controller.tick(const Duration(milliseconds: 16)), isFalse);
    });

    test('two 8 ms ticks match one 16 ms tick (refresh-rate independent)', () {
      final at60Hz = DepositSparkController(random: math.Random(99));
      final at120Hz = DepositSparkController(random: math.Random(99));
      addTearDown(at60Hz.dispose);
      addTearDown(at120Hz.dispose);

      at60Hz.start(screenSize: const Size(390, 844), isPizzaDay: false);
      at120Hz.start(screenSize: const Size(390, 844), isPizzaDay: false);

      at60Hz.tick(const Duration(milliseconds: 16));
      at120Hz.tick(const Duration(milliseconds: 8));
      at120Hz.tick(const Duration(milliseconds: 8));

      expect(at120Hz.particles.length, equals(at60Hz.particles.length));
      for (var i = 0; i < at60Hz.particles.length; i++) {
        expect(at120Hz.particles[i].x, equals(at60Hz.particles[i].x));
        expect(at120Hz.particles[i].y, equals(at60Hz.particles[i].y));
        expect(at120Hz.particles[i].life, equals(at60Hz.particles[i].life));
      }
    });

    test('spawns standard particles and stops when all particles expire', () {
      final controller = DepositSparkController(random: math.Random(42));
      addTearDown(controller.dispose);

      controller.start(
        screenSize: const Size(390, 844),
        isPizzaDay: false,
      );

      expect(controller.isActive, isTrue);
      expect(controller.particles, isNotEmpty);
      expect(controller.pizzaParticles, isEmpty);

      var ticks = 0;
      while (controller.tick(const Duration(milliseconds: 16))) {
        ticks++;
        expect(ticks, lessThan(500));
      }

      expect(ticks, greaterThan(0));
      expect(controller.isActive, isFalse);
      expect(controller.hasParticles, isFalse);
    });

    test('spawns pizza particles and stops when all particles expire', () {
      final controller = DepositSparkController(random: math.Random(42));
      addTearDown(controller.dispose);

      controller.start(
        screenSize: const Size(390, 844),
        isPizzaDay: true,
      );

      expect(controller.isActive, isTrue);
      expect(controller.pizzaParticles, isNotEmpty);
      expect(controller.particles, isEmpty);

      var ticks = 0;
      while (controller.tick(const Duration(milliseconds: 16))) {
        ticks++;
        expect(ticks, lessThan(200));
      }

      expect(ticks, greaterThan(0));
      expect(controller.isActive, isFalse);
      expect(controller.hasParticles, isFalse);
    });

    testWidgets(
      'restarts timeout when a second deposit arrives mid-celebration',
      (tester) async {
        var timeoutCalls = 0;
        final controller = DepositSparkController(
          random: math.Random(7),
          maxDuration: const Duration(seconds: 3),
        );
        addTearDown(controller.dispose);

        controller.start(
          screenSize: const Size(390, 844),
          isPizzaDay: false,
          onTimeout: () => timeoutCalls++,
        );

        await tester.pump(const Duration(seconds: 2));
        expect(controller.isActive, isTrue);
        expect(timeoutCalls, equals(0));

        // Second deposit arrives 2s into the first celebration.
        controller.start(
          screenSize: const Size(390, 844),
          isPizzaDay: false,
          onTimeout: () => timeoutCalls++,
        );

        // 1.5s later (3.5s after first deposit) the first timer must NOT have
        // cut short the second celebration.
        await tester.pump(const Duration(milliseconds: 1500));
        expect(controller.isActive, isTrue);
        expect(controller.hasParticles, isTrue);
        expect(timeoutCalls, equals(0));

        // After the full 3s from the second deposit, it stops cleanly.
        await tester.pump(const Duration(milliseconds: 1600));
        expect(controller.isActive, isFalse);
        expect(controller.hasParticles, isFalse);
        expect(timeoutCalls, equals(1));
      },
    );

    testWidgets('dispose cancels pending timeout and clears particles', (
      tester,
    ) async {
      var timeoutCalls = 0;
      final controller = DepositSparkController(
        random: math.Random(1),
        maxDuration: const Duration(seconds: 3),
      );

      controller.start(
        screenSize: const Size(390, 844),
        isPizzaDay: false,
        onTimeout: () => timeoutCalls++,
      );
      expect(controller.isActive, isTrue);

      controller.dispose();
      expect(controller.isActive, isFalse);
      expect(controller.hasParticles, isFalse);

      await tester.pump(const Duration(seconds: 5));
      expect(timeoutCalls, equals(0));
    });
  });
}
