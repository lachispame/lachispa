import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/wallet_info.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/providers/currency_settings_provider.dart';
import 'package:lachispa/providers/language_provider.dart';
import 'package:lachispa/providers/server_provider.dart';
import 'package:lachispa/providers/theme_provider.dart';
import 'package:lachispa/providers/wallet_provider.dart';
import 'package:lachispa/screens/6home_screen.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/services/wallet_service.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWalletService extends WalletService {
  int nextBalanceMsat = 1000000; // 1000 sats

  @override
  Future<List<WalletInfo>> getUserWallets({
    required String serverUrl,
    required String authToken,
  }) async {
    return [
      WalletInfo(
        id: 'w1',
        name: 'Primary',
        adminKey: 'admin-key',
        inKey: 'in-key',
        balanceMsat: nextBalanceMsat,
      ),
    ];
  }

  @override
  Future<WalletBalance> getWalletBalance({
    required String serverUrl,
    required String walletId,
    required String apiKey,
  }) async {
    return WalletBalance(
      id: walletId,
      name: 'Primary',
      balanceMsat: nextBalanceMsat,
    );
  }
}

class _FakeCurrencySettingsProvider extends CurrencySettingsProvider {
  @override
  List<String> get displaySequence => const ['sats', 'USD'];

  @override
  Future<String> convertSatsToFiat(int sats, String targetCurrency) async {
    return '0.50';
  }
}

/// Keeps the fiat conversion pending until the test completes it.
class _DelayedCurrencySettingsProvider extends _FakeCurrencySettingsProvider {
  final Completer<String> conversion = Completer<String>();

  @override
  Future<String> convertSatsToFiat(int sats, String targetCurrency) {
    return conversion.future;
  }
}

/// Switches the home balance from sats to USD and lets the cross-fade finish.
Future<void> _switchToUsd(WidgetTester tester) async {
  await tester.tap(find.text('1,000 sats'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Future<WalletProvider> _createLoadedWalletProvider(
  _FakeWalletService service,
) async {
  final provider = WalletProvider(service);
  await provider.initializeWallets(
    serverUrl: 'https://lnbits.test',
    authToken: 'test-jwt',
    username: 'alice',
  );
  return provider;
}

Widget _buildHomeApp({
  required WalletProvider walletProvider,
  required CurrencySettingsProvider currencyProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(AuthService()),
      ),
      ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
      ChangeNotifierProvider<LanguageProvider>(
        create: (_) => LanguageProvider(),
      ),
      ChangeNotifierProvider<ServerProvider>(
        create: (_) => ServerProvider(),
      ),
      ChangeNotifierProvider<CurrencySettingsProvider>.value(
        value: currencyProvider,
      ),
      ChangeNotifierProvider<ThemeProvider>(
        create: (_) => ThemeProvider(),
      ),
    ],
    child: MaterialApp(
      theme: chispaTheme(),
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeScreen(),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'background balance refreshes preserve the balance Column Element without recreating it',
    (tester) async {
      final walletService = _FakeWalletService();
      final walletProvider = await _createLoadedWalletProvider(walletService);
      final currencyProvider = _FakeCurrencySettingsProvider();

      await tester.pumpWidget(
        _buildHomeApp(
          walletProvider: walletProvider,
          currencyProvider: currencyProvider,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();

      final subtreeFinder = find.byKey(const ValueKey('sats|true'));
      final columnFinder = find.descendant(
        of: subtreeFinder,
        matching: find.byType(Column),
      );
      expect(find.text('1,000 sats'), findsOneWidget);
      expect(columnFinder, findsOneWidget);

      final subtreeElementBefore = tester.element(subtreeFinder);
      final columnElementBefore = tester.element(columnFinder);

      // Simulate a background auto-refresh with an unchanged balance.
      await walletProvider.refreshPrimaryBalance(
        serverUrl: 'https://lnbits.test',
      );
      await tester.pump();

      expect(
        identical(subtreeElementBefore, tester.element(subtreeFinder)),
        isTrue,
      );
      expect(
        identical(columnElementBefore, tester.element(columnFinder)),
        isTrue,
      );

      // Simulate a background auto-refresh with an updated balance.
      walletService.nextBalanceMsat = 2500000;
      await walletProvider.refreshPrimaryBalance(
        serverUrl: 'https://lnbits.test',
      );
      await tester.pump();

      expect(find.text('2,500 sats'), findsOneWidget);
      expect(
        identical(columnElementBefore, tester.element(columnFinder)),
        isTrue,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'toggling balance visibility animates via AnimatedSwitcher',
    (tester) async {
      final walletService = _FakeWalletService();
      final walletProvider = await _createLoadedWalletProvider(walletService);
      final currencyProvider = _FakeCurrencySettingsProvider();

      await tester.pumpWidget(
        _buildHomeApp(
          walletProvider: walletProvider,
          currencyProvider: currencyProvider,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();

      expect(find.byKey(const ValueKey('sats|true')), findsOneWidget);
      expect(find.byKey(const ValueKey('sats|false')), findsNothing);

      // Tap the visibility icon button.
      await tester.tap(find.byIcon(Icons.visibility));
      await tester.pump();

      // Mid-transition (150ms of 300ms): both outgoing and incoming children exist.
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const ValueKey('sats|true')), findsOneWidget);
      expect(find.byKey(const ValueKey('sats|false')), findsOneWidget);

      // Complete the 300ms AnimatedSwitcher transition (avoid pumpAndSettle due
      // to the repeating title glow animation).
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();

      expect(find.byKey(const ValueKey('sats|true')), findsNothing);
      expect(find.byKey(const ValueKey('sats|false')), findsOneWidget);
      expect(find.text('••• sats'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'switching currency triggers AnimatedSwitcher cross-fade to fiat display',
    (tester) async {
      final walletService = _FakeWalletService();
      final walletProvider = await _createLoadedWalletProvider(walletService);
      final currencyProvider = _FakeCurrencySettingsProvider();

      await tester.pumpWidget(
        _buildHomeApp(
          walletProvider: walletProvider,
          currencyProvider: currencyProvider,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();

      expect(find.byKey(const ValueKey('sats|true')), findsOneWidget);
      expect(find.byKey(const ValueKey('USD|true')), findsNothing);

      // Tap the balance to trigger _toggleCurrency.
      await tester.tap(find.text('1,000 sats'));
      await tester.pump();

      // Let the 300ms _flashController.forward() complete so setState updates
      // the active currency to USD.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      // Mid-transition of the 300ms AnimatedSwitcher cross-fade.
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const ValueKey('sats|true')), findsOneWidget);
      expect(find.byKey(const ValueKey('USD|true')), findsOneWidget);

      // Complete the cross-fade and flash reverse.
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();

      expect(find.byKey(const ValueKey('sats|true')), findsNothing);
      expect(find.byKey(const ValueKey('USD|true')), findsOneWidget);
      expect(find.text('USD 0.50'), findsOneWidget);
      expect(find.text('1,000 sats'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'a conversion that resolves while the balance is being hidden stays hidden',
    (tester) async {
      final walletService = _FakeWalletService();
      final walletProvider = await _createLoadedWalletProvider(walletService);
      final currencyProvider = _DelayedCurrencySettingsProvider();

      await tester.pumpWidget(
        _buildHomeApp(
          walletProvider: walletProvider,
          currencyProvider: currencyProvider,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();

      await _switchToUsd(tester);
      expect(find.byKey(const ValueKey('USD|true')), findsOneWidget);
      expect(find.textContaining('0.50'), findsNothing);

      // Hide the balance while the conversion is still pending.
      await tester.tap(find.byIcon(Icons.visibility));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // The outgoing child is still mounted when the conversion resolves.
      expect(find.byKey(const ValueKey('USD|true')), findsOneWidget);
      currencyProvider.conversion.complete('0.50');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const ValueKey('USD|true')), findsOneWidget);
      expect(find.textContaining('0.50'), findsNothing);
      expect(find.textContaining('1,000'), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      expect(find.byKey(const ValueKey('USD|true')), findsNothing);
      expect(find.text('••• USD'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'a conversion that resolves while switching away keeps the fiat layout on the outgoing child',
    (tester) async {
      final walletService = _FakeWalletService();
      final walletProvider = await _createLoadedWalletProvider(walletService);
      final currencyProvider = _DelayedCurrencySettingsProvider();

      await tester.pumpWidget(
        _buildHomeApp(
          walletProvider: walletProvider,
          currencyProvider: currencyProvider,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();

      final satsFontSize =
          tester.widget<Text>(find.text('1,000 sats')).style!.fontSize!;

      await _switchToUsd(tester);
      expect(find.byKey(const ValueKey('USD|true')), findsOneWidget);

      // Switch back to sats while the USD conversion is still pending.
      await tester.tap(
        find
            .descendant(
              of: find.byKey(const ValueKey('USD|true')),
              matching: find.byType(Text),
            )
            .first,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Both children are mounted mid cross-fade when the conversion resolves.
      expect(find.byKey(const ValueKey('USD|true')), findsOneWidget);
      expect(find.byKey(const ValueKey('sats|true')), findsOneWidget);
      currencyProvider.conversion.complete('0.50');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // The outgoing USD child keeps the fiat font size and its sats line.
      final usdText = tester.widget<Text>(find.text('USD 0.50'));
      expect(usdText.style!.fontSize!, lessThan(satsFontSize));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('USD|true')),
          matching: find.text('1,000 sats'),
        ),
        findsOneWidget,
      );
      // The incoming sats child is unaffected.
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const ValueKey('sats|true')),
                matching: find.text('1,000 sats'),
              ),
            )
            .style!
            .fontSize,
        satsFontSize,
      );

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      expect(find.byKey(const ValueKey('USD|true')), findsNothing);
      expect(find.text('1,000 sats'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
