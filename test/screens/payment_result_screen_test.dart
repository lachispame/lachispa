import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/screens/payment_result_screen.dart';
import 'package:lachispa/theme/themes.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme ?? chispaTheme(),
    home: child,
  );
}

void main() {
  testWidgets('completed state shows celebratory check, sparks, summary, and Done CTA', (tester) async {
    var donePressed = false;
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.completed,
          amountSats: 2500,
          fiatEquivalent: '≈ 2.10 USD',
          description: 'Coffee at LaChispa',
          destination: '03abcdef1234567890abcdef1234567890',
          feeMsat: -2000,
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: false,
          onDone: () => donePressed = true,
        ),
      ),
    );

    // Post-frame callback starts the bounded spark burst
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Payment sent!'), findsOneWidget);
    expect(find.text('Your Lightning payment is complete.'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.byKey(const ValueKey('payment-result-sparks')), findsOneWidget);
    expect(find.text('2500 sats'), findsOneWidget);
    expect(find.text('≈ 2.10 USD'), findsOneWidget);
    expect(find.text('Coffee at LaChispa'), findsOneWidget);
    expect(find.text('2 sats'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(donePressed, isTrue);

    // Bounded celebration stops cleanly with no pending timers
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('completed state preserves millisatoshi precision for fractional fees', (tester) async {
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

    await tester.pump();
    expect(find.text('1.234 sats'), findsOneWidget);

    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('completed state on Pizza Day renders pizza particles', (tester) async {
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

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.byKey(const ValueKey('payment-result-pizza-sparks')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('payment-result-sparks')), findsNothing);

    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('pending state shows sober warning badge without sparks', (tester) async {
    var donePressed = false;
    await tester.pumpWidget(
      _wrap(
        PaymentResultScreen(
          status: PaymentResultStatus.pending,
          amountSats: 5000,
          description: 'Pending invoice',
          timestamp: DateTime(2026, 12, 21, 11, 0),
          onDone: () => donePressed = true,
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Payment pending'), findsOneWidget);
    expect(
      find.text(
        'Your payment is still in flight. You can check its status in History.',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    expect(find.byKey(const ValueKey('payment-result-sparks')), findsNothing);
    expect(
      find.byKey(const ValueKey('payment-result-pizza-sparks')),
      findsNothing,
    );
    expect(find.text('5000 sats'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(donePressed, isTrue);
  });
}
