import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/models/decoded_invoice.dart';
import 'package:lachispa/providers/auth_provider.dart';
import 'package:lachispa/providers/currency_settings_provider.dart';
import 'package:lachispa/services/auth_service.dart';
import 'package:lachispa/screens/11amount_screen.dart';
import 'package:lachispa/screens/12invoice_confirm_screen.dart';
import 'package:lachispa/screens/16currency_settings_screen.dart';
import 'package:lachispa/theme/app_tokens.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:provider/provider.dart';

Widget _wrapWithTheme(ThemeData theme, Widget child) {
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
      theme: theme,
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  final allThemes = <String, ThemeData>{
    'LaChispa': chispaTheme(),
    'Light': lightTheme(),
    'Dark': darkTheme(),
    'Pizza Day': pizzaDayTheme(),
  };

  group('Theme backgroundGradient regression (#146)', () {
    for (final entry in allThemes.entries) {
      testWidgets(
        'InvoiceConfirmScreen uses t.backgroundGradient in ${entry.key} theme',
        (tester) async {
          final theme = entry.value;
          final expectedGradient = theme.extension<AppTokens>()!.backgroundGradient;
          final invoice = DecodedInvoice(
            amount: BigInt.from(100000),
            description: 'Test invoice',
            paymentHash: 'abcdef1234567890',
            createdAt: DateTime.now(),
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
            destination: '03abcdef1234567890',
            originalInvoice: 'lnbc100n1test',
          );

          await tester.pumpWidget(
            _wrapWithTheme(
              theme,
              InvoiceConfirmScreen(decodedInvoice: invoice),
            ),
          );
          await tester.pump();

          final containers = tester.widgetList<Container>(find.byType(Container));
          final hasExpectedBackground = containers.any((c) {
            final decoration = c.decoration;
            return decoration is BoxDecoration &&
                decoration.gradient == expectedGradient;
          });

          expect(hasExpectedBackground, isTrue);
        },
      );

      testWidgets(
        'AmountScreen uses t.backgroundGradient in ${entry.key} theme',
        (tester) async {
          final theme = entry.value;
          final expectedGradient = theme.extension<AppTokens>()!.backgroundGradient;

          await tester.pumpWidget(
            _wrapWithTheme(
              theme,
              const AmountScreen(
                destination: 'alice@lachispa.me',
                destinationType: 'lightning_address',
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));

          final containers = tester.widgetList<Container>(find.byType(Container));
          final hasExpectedBackground = containers.any((c) {
            final decoration = c.decoration;
            return decoration is BoxDecoration &&
                decoration.gradient == expectedGradient;
          });

          expect(hasExpectedBackground, isTrue);
        },
      );

      testWidgets(
        'CurrencySettingsScreen styles SATS with t.textAccent in ${entry.key} theme',
        (tester) async {
          final theme = entry.value;
          final tokens = theme.extension<AppTokens>()!;

          await tester.pumpWidget(
            _wrapWithTheme(theme, const CurrencySettingsScreen()),
          );
          await tester.pumpAndSettle();

          final satsText = tester.widget<Text>(find.text('SATS'));
          expect(satsText.style?.color, equals(tokens.textAccent));
          expect(satsText.style?.color, isNot(equals(const Color(0xFFFFD700))));

          final symbolText = tester.widget<Text>(find.text('sats'));
          expect(symbolText.style?.color, equals(tokens.textPrimary));
        },
      );
    }
  });

  group('Light theme input and dialog contrast regression (#193)', () {
    double contrastRatio(Color a, Color b) {
      final l1 = a.computeLuminance();
      final l2 = b.computeLuminance();
      final lighter = l1 > l2 ? l1 : l2;
      final darker = l1 > l2 ? l2 : l1;
      return (lighter + 0.05) / (darker + 0.05);
    }

    test('inputFill is visually distinct from dialogBackground and surface', () {
      expect(lightTokens.inputFill, isNot(equals(lightTokens.dialogBackground)));
      expect(lightTokens.inputFill, isNot(equals(lightTokens.surface)));
    });

    test('text and outline tokens meet contrast targets in light theme', () {
      expect(
        contrastRatio(lightTokens.textPrimary, lightTokens.inputFill),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(lightTokens.textSecondary, lightTokens.inputFill),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(lightTokens.textSecondary, lightTokens.dialogBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(lightTokens.textTertiary, lightTokens.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(lightTokens.outline, lightTokens.surface),
        greaterThanOrEqualTo(1.5),
      );
      expect(
        contrastRatio(lightTokens.outlineStrong, lightTokens.inputFill),
        greaterThanOrEqualTo(2.0),
      );
    });

    test('pizzaDayTokens inputFill is distinct and controls meet contrast targets', () {
      expect(
        pizzaDayTokens.inputFill,
        isNot(equals(pizzaDayTokens.dialogBackground)),
      );
      expect(
        pizzaDayTokens.inputFill,
        isNot(equals(pizzaDayTokens.surface)),
      );
      expect(
        contrastRatio(pizzaDayTokens.textPrimary, pizzaDayTokens.inputFill),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(pizzaDayTokens.textSecondary, pizzaDayTokens.inputFill),
        greaterThanOrEqualTo(4.5),
      );
      for (final stop in pizzaDayTokens.accentGradient.colors) {
        expect(
          contrastRatio(pizzaDayTokens.accentForeground, stop),
          greaterThanOrEqualTo(4.5),
        );
      }
      expect(
        contrastRatio(pizzaDayTokens.statusHealthy, pizzaDayTokens.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(pizzaDayTokens.statusWarning, pizzaDayTokens.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(pizzaDayTokens.outline, pizzaDayTokens.surface),
        greaterThanOrEqualTo(2.0),
      );
    });
  });
}
