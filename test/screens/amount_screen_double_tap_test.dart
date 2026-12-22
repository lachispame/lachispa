import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/decoded_invoice.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/providers/currency_settings_provider.dart';
import 'package:lachispa/screens/11amount_screen.dart';
import 'package:lachispa/screens/12invoice_confirm_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:provider/provider.dart';

class _FakeCurrencySettingsProvider extends CurrencySettingsProvider {
  _FakeCurrencySettingsProvider(this._onConvert);

  final Future<String> Function(int sats, String currencyCode) _onConvert;
  int conversionCalls = 0;

  @override
  List<String> get displaySequence => const ['sats', 'USD'];

  @override
  Future<void> updateServerUrl(String? serverUrl) async {}

  @override
  Future<void> loadExchangeRates({bool forceRefresh = false}) async {}

  @override
  Future<String> convertSatsToFiat(int sats, String currencyCode) {
    conversionCalls++;
    return _onConvert(sats, currencyCode);
  }
}

class _CountingNavigatorObserver extends NavigatorObserver {
  int pushCount = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    pushCount++;
  }
}

DecodedInvoice _testInvoice() {
  return DecodedInvoice(
    amount: BigInt.zero,
    description: 'Amountless test invoice',
    paymentHash: 'abcdef1234567890',
    createdAt: DateTime.now(),
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
    destination: '03abcdef1234567890',
    originalInvoice: 'lnbc1amountless',
  );
}

Widget _wrapAmountScreen({
  required _FakeCurrencySettingsProvider currencyProvider,
  required NavigatorObserver observer,
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(AuthService()),
      ),
      ChangeNotifierProvider<CurrencySettingsProvider>.value(
        value: currencyProvider,
      ),
    ],
    child: MaterialApp(
      theme: chispaTheme(),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      navigatorObservers: [observer],
      home: home,
    ),
  );
}

void main() {
  group('AmountScreen fiat double-tap guard (#161)', () {
    testWidgets(
      'disables SEND immediately and ignores double-tap during async fiat conversion',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final completers = <Completer<String>>[];
        final currencyProvider = _FakeCurrencySettingsProvider((_, __) {
          final c = Completer<String>();
          completers.add(c);
          return c.future;
        });
        final observer = _CountingNavigatorObserver();

        await tester.pumpWidget(
          _wrapAmountScreen(
            currencyProvider: currencyProvider,
            observer: observer,
            home: AmountScreen(
              destination: 'lnbc1amountless',
              destinationType: 'bolt11',
              decodedInvoice: _testInvoice(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Switch from sats -> USD, then enter "1".
        await tester.tap(find.text('sats'));
        await tester.pump();
        await tester.tap(find.text('1'));
        await tester.pump();

        // Tap SEND before the 800ms display debounce fires.
        final sendButtonFinder = find.byType(ElevatedButton).last;
        expect(
          tester.widget<ElevatedButton>(sendButtonFinder).onPressed,
          isNotNull,
        );

        await tester.tap(sendButtonFinder);
        await tester.pump();

        // Button must already be disabled while fiat conversion is in flight.
        expect(
          tester.widget<ElevatedButton>(sendButtonFinder).onPressed,
          isNull,
        );
        expect(currencyProvider.conversionCalls, 1);

        // Second tap while conversion is still pending must be a no-op.
        await tester.tap(sendButtonFinder, warnIfMissed: false);
        await tester.pump();
        expect(currencyProvider.conversionCalls, 1);

        final pushesBeforeComplete = observer.pushCount;

        // Complete fiat conversion (1 BTC = 100,000 USD -> 1 USD = 1,000 sats).
        completers.first.complete('100000.00');
        await tester.pumpAndSettle();

        // Only one InvoiceConfirmScreen route was pushed.
        expect(observer.pushCount, pushesBeforeComplete + 1);
        expect(find.byType(InvoiceConfirmScreen), findsOneWidget);
      },
    );

    testWidgets(
      're-enables SEND button when converted fiat amount rounds to 0 sats',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final completer = Completer<String>();
        final currencyProvider = _FakeCurrencySettingsProvider(
          (_, __) => completer.future,
        );
        final observer = _CountingNavigatorObserver();

        await tester.pumpWidget(
          _wrapAmountScreen(
            currencyProvider: currencyProvider,
            observer: observer,
            home: AmountScreen(
              destination: 'lnbc1amountless',
              destinationType: 'bolt11',
              decodedInvoice: _testInvoice(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.text('sats'));
        await tester.pump();
        await tester.tap(find.text('1'));
        await tester.pump();

        final sendButtonFinder = find.byType(ElevatedButton).last;
        await tester.tap(sendButtonFinder);
        await tester.pump();
        expect(
          tester.widget<ElevatedButton>(sendButtonFinder).onPressed,
          isNull,
        );

        // Huge BTC rate causes (1 / 1e12) * 1e8 = 0.0001 -> rounds to 0 sats.
        completer.complete('1000000000000');
        await tester.pumpAndSettle();

        expect(
          tester.widget<ElevatedButton>(sendButtonFinder).onPressed,
          isNotNull,
        );
        expect(find.byType(InvoiceConfirmScreen), findsNothing);
      },
    );

    testWidgets(
      'handles widget disposal while fiat conversion is in flight without throwing',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final completer = Completer<String>();
        final currencyProvider = _FakeCurrencySettingsProvider(
          (_, __) => completer.future,
        );
        final observer = _CountingNavigatorObserver();

        await tester.pumpWidget(
          _wrapAmountScreen(
            currencyProvider: currencyProvider,
            observer: observer,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AmountScreen(
                      destination: 'lnbc1amountless',
                      destinationType: 'bolt11',
                      decodedInvoice: _testInvoice(),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('sats'));
        await tester.pump();
        await tester.tap(find.text('1'));
        await tester.pump();

        await tester.tap(find.byType(ElevatedButton).last);
        await tester.pump();

        // Navigate back while conversion is still pending.
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();

        // Complete after dispose — must not throw.
        completer.complete('100000.00');
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
