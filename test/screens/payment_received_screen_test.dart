import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/screens/payment_received_screen.dart';
import 'package:lachispa/theme/themes.dart';

Widget _wrap(
  Widget home, {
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
    home: home,
  );
}

const _sparksKey = ValueKey('payment-received-sparks');
const _amountKey = ValueKey('payment-received-amount');

String _amountText(WidgetTester tester) {
  return tester.widget<Text>(find.byKey(_amountKey)).textSpan!.toPlainText();
}

PaymentReceivedScreen _screen({
  String? description = 'Coffee and bread',
  String? fiatEquivalent = '12.60 USD',
  VoidCallback? onDone,
  bool isPizzaDay = false,
}) {
  return PaymentReceivedScreen(
    amountSats: 21000,
    fiatEquivalent: fiatEquivalent,
    description: description,
    timestamp: DateTime(2026, 12, 21, 10, 30),
    isPizzaDay: isPizzaDay,
    onDone: onDone ?? () {},
  );
}

void main() {
  testWidgets('shows the received amount, details and Done', (tester) async {
    var donePressed = false;
    await tester.pumpWidget(
      _wrap(_screen(onDone: () => donePressed = true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Payment received!'), findsOneWidget);
    expect(_amountText(tester), '+21,000 sats');
    expect(find.text('12.60 USD'), findsOneWidget);
    expect(find.text('Coffee and bread'), findsOneWidget);
    expect(find.text('21/12/2026 · 10:30'), findsOneWidget);
    expect(find.byKey(_sparksKey), findsOneWidget);

    // Nothing that belongs to a sent payment.
    expect(find.text('Fee'), findsNothing);
    expect(find.text('Destination'), findsNothing);
    expect(find.text('PAYMENT RECEIPT'), findsNothing);

    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(donePressed, isTrue);
  });

  testWidgets('counts the amount up from zero', (tester) async {
    await tester.pumpWidget(_wrap(_screen()));
    await tester.pump();
    expect(_amountText(tester), '+0 sats');

    // Mid count-up: somewhere between zero and the final amount.
    await tester.pump(const Duration(milliseconds: 1300));
    final mid = _amountText(tester);
    expect(mid, isNot('+0 sats'));
    expect(mid, isNot('+21,000 sats'));

    await tester.pumpAndSettle();
    expect(_amountText(tester), '+21,000 sats');
  });

  testWidgets('omits the description cell and fiat line when not provided',
      (tester) async {
    await tester.pumpWidget(
      _wrap(_screen(description: '  ', fiatEquivalent: null)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Description'), findsNothing);
    expect(find.text('12.60 USD'), findsNothing);
    expect(find.text('Date & time'), findsOneWidget);
  });

  testWidgets('shows the final amount at once when animations are disabled',
      (tester) async {
    await tester.pumpWidget(_wrap(_screen(), disableAnimations: true));
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(_amountText(tester), '+21,000 sats');
  });

  testWidgets('renders on Pizza Day', (tester) async {
    await tester.pumpWidget(
      _wrap(_screen(isPizzaDay: true), theme: pizzaDayTheme()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(find.text('Payment received!'), findsOneWidget);
  });

  testWidgets('scrolls instead of overflowing in landscape with large text',
      (tester) async {
    tester.view.physicalSize = const Size(568, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        PaymentReceivedScreen(
          amountSats: 2100000000,
          fiatEquivalent: '1,260,000.00 USD',
          description:
              'A very long description that wraps onto several lines of the cell',
          timestamp: DateTime(2026, 12, 21, 10, 30),
          isPizzaDay: false,
          onDone: () {},
        ),
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(tester.getBottomLeft(find.text('Done')).dy, lessThanOrEqualTo(320));
    await tester.scrollUntilVisible(find.text('Date & time'), 80);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone without overflowing', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(_screen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  group('PaymentReceivedScreen.show', () {
    testWidgets('replaces the receive flow and Done returns to the first route',
        (tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: chispaTheme(),
          home: const Scaffold(body: Text('home')),
        ),
      );

      // Home -> Receive -> a sheet open over Receive.
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('receive')),
        ),
      );
      await tester.pumpAndSettle();
      showModalBottomSheet<void>(
        context: tester.element(find.text('receive')),
        builder: (_) => const Text('nfc sheet'),
      );
      await tester.pumpAndSettle();
      expect(find.text('nfc sheet'), findsOneWidget);

      PaymentReceivedScreen.show(
        navigatorKey.currentState!,
        amountSats: 21000,
        description: 'Coffee and bread',
        timestamp: DateTime(2026, 12, 21, 10, 30),
      );
      await tester.pumpAndSettle();

      expect(find.text('Payment received!'), findsOneWidget);
      // Offstage routes included: removed, not merely covered.
      expect(find.text('nfc sheet', skipOffstage: false), findsNothing);
      expect(find.text('receive', skipOffstage: false), findsNothing);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('home'), findsOneWidget);
      expect(find.text('Payment received!'), findsNothing);
      expect(navigatorKey.currentState!.canPop(), isFalse);
    });

    testWidgets('system back also returns to the first route', (tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: chispaTheme(),
          home: const Scaffold(body: Text('home')),
        ),
      );
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('receive')),
        ),
      );
      await tester.pumpAndSettle();

      PaymentReceivedScreen.show(navigatorKey.currentState!, amountSats: 1000);
      await tester.pumpAndSettle();

      await navigatorKey.currentState!.maybePop();
      await tester.pumpAndSettle();

      expect(find.text('home'), findsOneWidget);
      expect(find.text('Payment received!'), findsNothing);
    });
  });
}
