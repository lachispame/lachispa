import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/screens/payment_result_screen.dart';
import 'package:lachispa/theme/themes.dart';

Widget _wrap(
  Widget child, {
  ThemeData? theme,
  bool disableAnimations = false,
  double textScale = 1.0,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme ?? chispaTheme(),
    builder: (context, app) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: app!,
    ),
    home: child,
  );
}

const _paidGreen = Color(0xFF4ADE80);
const _sparksKey = ValueKey('payment-result-sparks');
const _receiptKey = ValueKey('payment-result-receipt');
const _bandKey = ValueKey('payment-result-band');

const _detailsKey = ValueKey('payment-result-details');

Color _bandColor(WidgetTester tester) {
  final band = tester.widget<AnimatedContainer>(find.byKey(_bandKey));
  return (band.decoration! as BoxDecoration).color!;
}

PaymentResultScreen _pendingScreen({
  PaymentStatusPoller? pollStatus,
  int maxPolls = 40,
}) {
  return PaymentResultScreen(
    status: PaymentResultStatus.pending,
    amountSats: 5000,
    description: 'Pending invoice',
    destination: 'maria@lachispa.me',
    feeMsat: -50000, // fee reserve reported while pending
    timestamp: DateTime(2026, 12, 21, 11, 0),
    isPizzaDay: false,
    onDone: () {},
    pollStatus: pollStatus,
    pollInterval: const Duration(seconds: 3),
    maxPolls: maxPolls,
  );
}

void main() {
  group('PaymentResultStatus.fromLnbits', () {
    test('celebrates only explicit success values', () {
      for (final status in ['success', 'complete', 'settled', 'paid', 'SUCCESS']) {
        expect(
          PaymentResultStatus.fromLnbits(status),
          PaymentResultStatus.completed,
          reason: status,
        );
      }
    });

    test('treats pending, missing and unrecognized values as pending', () {
      for (final status in ['pending', null, 'unknown', '', 42]) {
        expect(
          PaymentResultStatus.fromLnbits(status),
          PaymentResultStatus.pending,
          reason: '$status',
        );
      }
    });

    test('maps failed to the failed state', () {
      expect(
        PaymentResultStatus.fromLnbits('failed'),
        PaymentResultStatus.failed,
      );
      expect(
        PaymentResultStatus.fromLnbits('FAILED'),
        PaymentResultStatus.failed,
      );
    });
  });

  testWidgets('completed state shows green band, sparks and a printed receipt',
      (tester) async {
    var donePressed = false;
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.completed,
          amountSats: 21000,
          fiatEquivalent: '12.60 USD',
          description: 'Coffee at LaChispa',
          destination: '03abcdef1234567890abcdef1234567890',
          feeMsat: -2000,
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: false,
          onDone: () => donePressed = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(_bandColor(tester), _paidGreen);
    expect(find.text('Payment sent!'), findsOneWidget);
    expect(find.text('Your Lightning payment is complete.'), findsOneWidget);
    expect(find.byKey(_sparksKey), findsOneWidget);
    expect(find.byKey(_receiptKey), findsOneWidget);
    expect(find.text('PAYMENT RECEIPT'), findsOneWidget);
    expect(find.text('21,000 sats'), findsOneWidget);
    expect(find.text('12.60 USD'), findsOneWidget);
    expect(find.text('Coffee at LaChispa'), findsOneWidget);
    expect(find.text('03abcdef1234...34567890'), findsOneWidget);
    expect(find.text('2 sats'), findsOneWidget);
    expect(find.text('21/12/2026 · 10:30'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(donePressed, isTrue);
  });

  testWidgets('keeps millisatoshi precision for fractional fees',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.completed,
          amountSats: 1000,
          feeMsat: -1234,
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: false,
          onDone: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1.234 sats'), findsOneWidget);
  });

  testWidgets('omits optional rows that were not provided', (tester) async {
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.completed,
          amountSats: 1000,
          description: '   ',
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: false,
          onDone: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Description'), findsNothing);
    expect(find.text('Destination'), findsNothing);
    expect(find.text('Fee'), findsNothing);
    expect(find.text('Date & time'), findsOneWidget);
  });

  testWidgets('completed state renders on Pizza Day', (tester) async {
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.completed,
          amountSats: 1000,
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: true,
          onDone: () {},
        ),
        theme: pizzaDayTheme(),
      ),
    );
    // Mid-burst frame: the pizza particles are being painted.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    // The paid green is fixed; it does not follow the theme.
    expect(_bandColor(tester), _paidGreen);
    expect(find.byKey(_sparksKey), findsOneWidget);
  });

  testWidgets('pending state is an amber card without receipt, sparks or fee',
      (tester) async {
    await tester.pumpWidget(_wrap(_pendingScreen()));
    await tester.pumpAndSettle();

    expect(_bandColor(tester), chispaTokens.statusWarning);
    expect(find.text('Payment pending'), findsOneWidget);
    expect(
      find.text(
        'Your payment is still in flight. You can check its status in History.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    expect(find.byKey(_sparksKey), findsNothing);
    expect(find.byKey(_receiptKey), findsNothing);
    expect(find.byKey(_detailsKey), findsOneWidget);
    expect(find.text('PAYMENT RECEIPT'), findsNothing);
    expect(find.text('5,000 sats'), findsOneWidget);
    expect(find.text('maria@lachispa.me'), findsOneWidget);
    // The pending fee is only the reserve, so it is not shown.
    expect(find.text('Fee'), findsNothing);
    expect(find.text('50 sats'), findsNothing);
  });

  testWidgets('failed state shows the error band and no receipt',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.failed,
          amountSats: 5000,
          timestamp: DateTime(2026, 12, 21, 11, 0),
          isPizzaDay: false,
          onDone: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(_bandColor(tester), chispaTokens.statusUnhealthy);
    expect(find.text('Payment failed'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.byKey(_receiptKey), findsNothing);
    expect(find.byKey(_sparksKey), findsNothing);
  });

  group('automatic confirmation', () {
    testWidgets('turns a pending payment into a printed receipt when it settles',
        (tester) async {
      final answers = [
        const PaymentStatusUpdate(PaymentResultStatus.pending),
        const PaymentStatusUpdate(PaymentResultStatus.completed, feeMsat: -3000),
      ];
      var calls = 0;
      await tester.pumpWidget(
        _wrap(_pendingScreen(pollStatus: () async => answers[calls++])),
      );
      await tester.pumpAndSettle();
      expect(calls, 0);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Payment pending'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      // Done never disappears while the result replays.
      expect(find.text('Done').hitTestable(), findsOneWidget);
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(_bandColor(tester), _paidGreen);
      expect(find.text('Payment sent!'), findsOneWidget);
      expect(find.byKey(_receiptKey), findsOneWidget);
      expect(find.byKey(_detailsKey), findsNothing);
      expect(find.text('PAYMENT RECEIPT'), findsOneWidget);
      // The final fee replaces the reserve.
      expect(find.text('3 sats'), findsOneWidget);

      // Final: no more checks.
      await tester.pump(const Duration(seconds: 10));
      expect(calls, 2);
    });

    testWidgets('turns a pending payment into the failed state', (tester) async {
      await tester.pumpWidget(
        _wrap(
          _pendingScreen(
            pollStatus: () async =>
                const PaymentStatusUpdate(PaymentResultStatus.failed),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(_bandColor(tester), chispaTokens.statusUnhealthy);
      expect(find.text('Payment failed'), findsOneWidget);
      expect(find.byKey(_receiptKey), findsNothing);
    });

    testWidgets('keeps the pending state when a check throws', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          _pendingScreen(
            pollStatus: () async {
              calls++;
              throw Exception('timeout');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Payment pending'), findsOneWidget);
    });

    testWidgets('stops checking after maxPolls', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          _pendingScreen(
            maxPolls: 2,
            pollStatus: () async {
              calls++;
              return const PaymentStatusUpdate(PaymentResultStatus.pending);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 3));
      }

      expect(calls, 2);
      expect(find.text('Payment pending'), findsOneWidget);
    });

    testWidgets('stops checking when the screen is closed', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          _pendingScreen(
            pollStatus: () async {
              calls++;
              return const PaymentStatusUpdate(PaymentResultStatus.pending);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      expect(calls, 1);

      await tester.pumpWidget(_wrap(const SizedBox()));
      await tester.pump(const Duration(seconds: 10));
      expect(calls, 1);
    });

    testWidgets('does not check a payment that is already final',
        (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          PaymentResultScreen(
            status: PaymentResultStatus.completed,
            amountSats: 1000,
            timestamp: DateTime(2026, 12, 21, 10, 30),
            isPizzaDay: false,
            onDone: () {},
            pollStatus: () async {
              calls++;
              return const PaymentStatusUpdate(PaymentResultStatus.completed);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));

      expect(calls, 0);
    });
  });

  testWidgets('shows the receipt already printed when animations are disabled',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.completed,
          amountSats: 1000,
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: false,
          onDone: () {},
        ),
        disableAnimations: true,
      ),
    );
    // A single frame, no time elapsed.
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    final receiptTop = tester.getTopLeft(find.byKey(_receiptKey)).dy;
    final bandBottom = tester.getBottomLeft(find.byKey(_bandKey)).dy;
    expect(receiptTop, greaterThanOrEqualTo(bandBottom));
  });

  testWidgets('fits a small phone without overflowing', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.completed,
          amountSats: 2100000000,
          fiatEquivalent: '1,260,000.00 USD',
          description:
              'A very long description that wraps onto several lines of the receipt',
          destination: 'someone-with-a-long-name@lachispa.me',
          feeMsat: -123456,
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: false,
          onDone: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolls instead of overflowing in landscape with large text',
      (tester) async {
    tester.view.physicalSize = const Size(568, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.pending,
          amountSats: 21000,
          description: 'Coffee at LaChispa',
          destination: 'maria@lachispa.me',
          feeMsat: -2000,
          timestamp: DateTime(2026, 12, 21, 10, 30),
          onDone: () {},
        ),
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Done stays pinned on screen and the receipt is reachable by scrolling.
    expect(tester.getBottomLeft(find.text('Done')).dy, lessThanOrEqualTo(320));
    await tester.scrollUntilVisible(find.text('Date & time'), 80);
    expect(tester.takeException(), isNull);
    expect(find.text('Date & time').hitTestable(), findsOneWidget);
  });
}
