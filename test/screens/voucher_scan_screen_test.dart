import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';
import 'package:lachispa/screens/voucher_scan_screen.dart';
import 'package:lachispa/theme/app_tokens.dart';
import 'package:lachispa/theme/themes.dart';

void main() {
  // The round "Scan QR" button paints `accentGradient`, so its icon and label
  // must use `accentForeground`. `textPrimary` was dark on blue in Light and
  // dark brown on tomato in Pizza Day (2.31:1 against the gradient start).
  for (final (name, theme, tokens) in <(String, ThemeData, AppTokens)>[
    ('LaChispa', chispaTheme(), chispaTokens),
    ('Light', lightTheme(), lightTokens),
    ('Dark', darkTheme(), darkTokens),
    ('Pizza Day', pizzaDayTheme(), pizzaDayTokens),
  ]) {
    testWidgets('scan button ink uses accentForeground in $name theme (#193)',
        (tester) async {
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = const Size(392 * 2.0, 851 * 2.0);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const VoucherScanScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final icon = tester.widget<Icon>(find.byIcon(Icons.qr_code_scanner));
      expect(icon.color, tokens.accentForeground);

      final label = tester.widget<Text>(find.text('Scan QR'));
      expect(label.style?.color, tokens.accentForeground);
    });
  }
}
