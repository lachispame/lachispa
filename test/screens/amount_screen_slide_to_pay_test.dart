import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/decoded_invoice.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/providers/currency_settings_provider.dart';
import 'package:lachispa/screens/11amount_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:lachispa/widgets/slide_to_pay.dart';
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

Widget _wrapAmountScreen(
  Widget child, {
  Locale locale = const Locale('es'),
  CurrencySettingsProvider? currencyProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(AuthService()),
      ),
      if (currencyProvider != null)
        ChangeNotifierProvider<CurrencySettingsProvider>.value(
          value: currencyProvider,
        )
      else
        ChangeNotifierProvider<CurrencySettingsProvider>(
          create: (_) => CurrencySettingsProvider(),
        ),
    ],
    child: MaterialApp(
      theme: chispaTheme(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

DecodedInvoice _amountlessInvoice() {
  return DecodedInvoice(
    amount: BigInt.zero,
    description: 'Amountless invoice',
    paymentHash: 'abcdef1234567890',
    createdAt: DateTime.now(),
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
    destination: '03abcdef1234567890',
    originalInvoice: 'lnbc1amountless',
  );
}

void main() {
  group('AmountScreen SlideToPay & localized button (#170)', () {
    testWidgets(
      'bolt11 amountless invoice shows localized Continue button without SlideToPay or hardcoded SEND',
      (tester) async {
        tester.view.physicalSize = const Size(720, 1600);
        tester.view.devicePixelRatio = 2.0; // 360 x 800 mobile
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapAmountScreen(
            AmountScreen(
              destination: 'lnbc1amountless',
              destinationType: 'bolt11',
              decodedInvoice: _amountlessInvoice(),
            ),
            locale: const Locale('es'),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.byType(SlideToPay), findsNothing);
        expect(find.text('Continuar'), findsOneWidget);
        expect(find.textContaining('SEND'), findsNothing);

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'lightning_address on mobile renders SlideToPay slider disabled at 0 and enabled after entering amount',
      (tester) async {
        tester.view.physicalSize = const Size(720, 1600);
        tester.view.devicePixelRatio = 2.0; // 360 x 800 mobile
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapAmountScreen(
            const AmountScreen(
              destination: 'alice@example.com',
              destinationType: 'lightning_address',
            ),
            locale: const Locale('es'),
          ),
        );
        await tester.pump();
        await tester.pump();

        final slideFinder = find.byType(SlideToPay);
        expect(slideFinder, findsOneWidget);

        var slide = tester.widget<SlideToPay>(slideFinder);
        expect(slide.useButtonFallback, isFalse);
        expect(slide.isDisabled, isTrue);
        expect(slide.label, 'Desliza para pagar');
        expect(find.textContaining('SEND'), findsNothing);

        await tester.tap(find.text('5'));
        await tester.pump();

        slide = tester.widget<SlideToPay>(slideFinder);
        expect(slide.isDisabled, isFalse);

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'lnurl on wide/desktop layout renders SlideToPay button fallback with localized amount label',
      (tester) async {
        tester.view.physicalSize = const Size(2000, 1600);
        tester.view.devicePixelRatio = 2.0; // 1000 x 800 desktop
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapAmountScreen(
            const AmountScreen(
              destination: 'lnurl1test',
              destinationType: 'lnurl',
            ),
            locale: const Locale('es'),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.text('1'));
        await tester.tap(find.text('000'));
        await tester.pump();

        final slideFinder = find.byType(SlideToPay);
        expect(slideFinder, findsOneWidget);

        final slide = tester.widget<SlideToPay>(slideFinder);
        expect(slide.useButtonFallback, isTrue);
        expect(slide.isDisabled, isFalse);
        expect(slide.label, 'Enviar 1,000 sats');
        expect(find.textContaining('SEND'), findsNothing);

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'sliding past 85% in fiat mode locks SlideToPay immediately even if C is pressed during conversion',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 2400);
        tester.view.devicePixelRatio = 2.0; // 700 x 1200 mobile (< 768)
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final completer = Completer<String>();
        final currencyProvider = _FakeCurrencySettingsProvider(
          (_, __) => completer.future,
        );

        await tester.pumpWidget(
          _wrapAmountScreen(
            const AmountScreen(
              destination: 'alice@example.com',
              destinationType: 'lightning_address',
            ),
            locale: const Locale('es'),
            currencyProvider: currencyProvider,
          ),
        );
        await tester.pump();
        await tester.pump();

        // Switch to USD and enter "1".
        await tester.tap(find.text('sats'));
        await tester.pump();
        await tester.tap(find.text('1'));
        await tester.pump();

        // Drag SlideToPay past 85% and release.
        final slideFinder = find.byType(SlideToPay);
        await tester.ensureVisible(slideFinder);
        await tester.pump();
        final rect = tester.getRect(slideFinder);
        await tester.dragFrom(
          Offset(rect.left + 28, rect.center.dy),
          Offset(rect.width, 0),
        );
        await tester.pump();

        // Must immediately be loading while fiat conversion is in flight.
        expect(tester.widget<SlideToPay>(slideFinder).isLoading, isTrue);
        expect(currencyProvider.conversionCalls, 1);

        // Pressing C, digits, or currency toggle during conversion must NOT
        // unlock, edit the confirmed amount, or switch currency.
        await tester.tap(find.text('C'));
        await tester.pump();
        await tester.tap(find.text('2'));
        await tester.pump();
        await tester.tap(find.text('USD'));
        await tester.pump();
        expect(tester.widget<SlideToPay>(slideFinder).isLoading, isTrue);
        expect(find.text('USD'), findsOneWidget);
        expect(find.text('CUP'), findsNothing);
        expect(find.text('12'), findsNothing);

        // Complete conversion with huge rate -> 0 sats -> invalid_amount_error
        // and control unlocks cleanly via finally.
        completer.complete('1000000000000');
        await tester.pumpAndSettle();

        expect(tester.widget<SlideToPay>(slideFinder).isLoading, isFalse);
        expect(currencyProvider.conversionCalls, 1);
      },
    );
  });
}
