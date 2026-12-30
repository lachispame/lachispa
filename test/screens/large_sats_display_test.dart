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

Widget _wrapScreen(Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(AuthService()),
      ),
      ChangeNotifierProvider<CurrencySettingsProvider>(
        create: (_) => CurrencySettingsProvider(),
      ),
    ],
    child: MaterialApp(
      theme: chispaTheme(),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  group('Large satoshi amount scaling & keypad cap (#168)', () {
    testWidgets(
      'InvoiceConfirmScreen keeps huge satoshi amount on one line at 360 dp without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(720, 1600);
        tester.view.devicePixelRatio = 2.0; // 360 x 800 logical dp
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final invoice = DecodedInvoice(
          amount: BigInt.from(2100000000000000),
          description: 'Large amount invoice',
          paymentHash: 'abcdef1234567890',
          createdAt: DateTime.now(),
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
          destination: '03abcdef1234567890',
          originalInvoice: 'lnbc1large',
        );

        await tester.pumpWidget(
          _wrapScreen(
            InvoiceConfirmScreen(
              decodedInvoice: invoice,
              overrideAmountSats: 2100000000000000,
            ),
          ),
        );
        await tester.pump();

        final textFinder = find.text('2,100,000,000,000,000 sats');
        expect(textFinder, findsOneWidget);

        final textWidget = tester.widget<Text>(textFinder);
        expect(textWidget.maxLines, 1);

        final fittedBoxFinder = find.ancestor(
          of: textFinder,
          matching: find.byType(FittedBox),
        );
        expect(fittedBoxFinder, findsOneWidget);
        expect(
          tester.widget<FittedBox>(fittedBoxFinder).fit,
          BoxFit.scaleDown,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AmountScreen caps keypad input at 16 digits and renders on one line at 360 dp',
      (tester) async {
        tester.view.physicalSize = const Size(720, 1600);
        tester.view.devicePixelRatio = 2.0; // 360 x 800 logical dp
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapScreen(
            const AmountScreen(
              destination: 'user@example.com',
              destinationType: 'lightning_address',
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Pressing 000 on 0 keeps 0 sats.
        await tester.tap(find.text('000'));
        await tester.pump();
        expect(find.text('0 sats'), findsOneWidget);

        // Enter 1 followed by five '000' taps (16 digits total: 1,000,000,000,000,000).
        await tester.tap(find.text('1'));
        await tester.pump();
        for (var i = 0; i < 5; i++) {
          await tester.tap(find.text('000'));
          await tester.pump();
        }

        // Extra digit and '00' taps beyond 16 digits must be ignored.
        await tester.tap(find.text('9'));
        await tester.tap(find.text('00'));
        await tester.pump();

        final textFinder = find.text('1,000,000,000,000,000 sats');
        expect(textFinder, findsOneWidget);

        final textWidget = tester.widget<Text>(textFinder);
        expect(textWidget.maxLines, 1);

        final fittedBoxFinder = find.ancestor(
          of: textFinder,
          matching: find.byType(FittedBox),
        );
        expect(fittedBoxFinder, findsOneWidget);
        expect(
          tester.widget<FittedBox>(fittedBoxFinder).fit,
          BoxFit.scaleDown,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
      },
    );
  });
}
