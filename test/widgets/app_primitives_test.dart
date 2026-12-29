import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:lachispa/widgets/app_buttons.dart';
import 'package:lachispa/widgets/app_card.dart';
import 'package:lachispa/widgets/app_header.dart';
import 'package:lachispa/widgets/app_snackbar.dart';

Widget _wrap(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? chispaTheme(),
    home: Scaffold(body: SafeArea(child: child)),
  );
}

void main() {
  group('AppHeader', () {
    testWidgets('renders 48x48 back button with arrow_back and trailing action',
        (tester) async {
      bool backTapped = false;
      bool trailingTapped = false;

      await tester.pumpWidget(
        _wrap(
          AppHeader(
            title: 'Settings',
            onBack: () => backTapped = true,
            trailing: AppHeaderIconButton(
              icon: Icons.refresh,
              tooltip: 'Refresh',
              onPressed: () => trailingTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Settings'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      final backInk = tester.getSize(find.byType(InkWell).first);
      expect(backInk.width, greaterThanOrEqualTo(48));
      expect(backInk.height, greaterThanOrEqualTo(48));

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pump();
      expect(backTapped, isTrue);

      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pump();
      expect(trailingTapped, isTrue);
    });
  });

  group('AppCard', () {
    testWidgets('interactive card uses InkWell and handles taps',
        (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        _wrap(
          AppCard(
            semanticLabel: 'Open item',
            onTap: () => tapped = true,
            child: const Text('Card body'),
          ),
        ),
      );

      expect(find.byType(InkWell), findsOneWidget);
      await tester.tap(find.text('Card body'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('static card omits InkWell when non-interactive',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AppCard(
            child: Text('Static body'),
          ),
        ),
      );

      expect(find.byType(InkWell), findsNothing);
      expect(find.text('Static body'), findsOneWidget);
    });
  });

  group('AppPrimaryButton & AppSecondaryButton', () {
    testWidgets('primary button triggers onPressed and respects isLoading',
        (tester) async {
      int taps = 0;

      await tester.pumpWidget(
        _wrap(
          AppPrimaryButton(
            label: 'Send',
            icon: Icons.north_east,
            onPressed: () => taps++,
          ),
        ),
      );

      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(taps, 1);

      await tester.pumpWidget(
        _wrap(
          AppPrimaryButton(
            label: 'Send',
            isLoading: true,
            onPressed: () => taps++,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AppPrimaryButton));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('secondary button renders across all 4 themes', (tester) async {
      final themes = [
        chispaTheme(),
        lightTheme(),
        darkTheme(),
        pizzaDayTheme(),
      ];

      for (final theme in themes) {
        int taps = 0;
        await tester.pumpWidget(
          _wrap(
            AppSecondaryButton(
              label: 'Receive',
              icon: Icons.south_east,
              onPressed: () => taps++,
            ),
            theme: theme,
          ),
        );

        await tester.tap(find.text('Receive'));
        await tester.pump();
        expect(taps, 1);
      }
    });
  });

  group('AppSnackBar', () {
    testWidgets('shows error, success, and info snackbars', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => AppSnackBar.showError(context, 'Boom'),
                  child: const Text('Error'),
                ),
                TextButton(
                  onPressed: () => AppSnackBar.showSuccess(context, 'Saved'),
                  child: const Text('Success'),
                ),
                TextButton(
                  onPressed: () => AppSnackBar.showInfo(context, 'Heads up'),
                  child: const Text('Info'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Error'));
      await tester.pump();
      expect(find.text('Boom'), findsOneWidget);

      await tester.tap(find.text('Success'));
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);

      await tester.tap(find.text('Info'));
      await tester.pump();
      expect(find.text('Heads up'), findsOneWidget);
    });
  });
}
