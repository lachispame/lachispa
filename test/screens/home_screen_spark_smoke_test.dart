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

  testWidgets(
    'HomeScreen runs no ticker while idle and disposes cleanly',
    (tester) async {
      await tester.pumpWidget(_buildHomeApp());

      // Let the 280ms entrance stagger animation finish.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      // Nothing should be ticking while idle: the title glow loop was removed
      // in #157 and the spark ticker only runs during a deposit (#147).
      expect(tester.binding.transientCallbackCount, equals(0));

      // Advance several idle frames and confirm no ticker activates.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.binding.transientCallbackCount, equals(0));

      // Unmount HomeScreen; Flutter's test binding verifies !timersPending.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
