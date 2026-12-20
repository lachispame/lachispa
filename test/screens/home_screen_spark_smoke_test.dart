import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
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

Widget _buildHomeApp() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(AuthService()),
      ),
      ChangeNotifierProvider<WalletProvider>(
        create: (_) => WalletProvider(WalletService()),
      ),
      ChangeNotifierProvider<LanguageProvider>(
        create: (_) => LanguageProvider(),
      ),
      ChangeNotifierProvider<ServerProvider>(
        create: (_) => ServerProvider(),
      ),
      ChangeNotifierProvider<CurrencySettingsProvider>(
        create: (_) => CurrencySettingsProvider(),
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

  testWidgets('HomeScreen disposes cleanly with no pending timers while idle', (
    tester,
  ) async {
    await tester.pumpWidget(_buildHomeApp());
    // Advance several 16ms frames while idle (cannot use pumpAndSettle due to
    // the intentional infinite _glowController animation on the title).
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    // Unmount HomeScreen; Flutter's test binding asserts !timersPending after
    // the test body completes.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('HomeScreen disposes safely before post-frame callback runs', (
    tester,
  ) async {
    await tester.pumpWidget(_buildHomeApp());
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
