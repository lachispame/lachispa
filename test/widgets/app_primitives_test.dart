import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/theme/app_tokens.dart';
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

    testWidgets('primary loading spinner contrasts with its background',
        (tester) async {
      for (final theme in [
        chispaTheme(),
        lightTheme(),
        darkTheme(),
        pizzaDayTheme(),
      ]) {
        await tester.pumpWidget(
          _wrap(
            AppPrimaryButton(label: 'Send', isLoading: true, onPressed: () {}),
            theme: theme,
          ),
        );
        // MaterialApp animates between themes; wait for the new tokens.
        await tester.pump(const Duration(milliseconds: 300));

        final tokens = theme.extension<AppTokens>()!;
        final spinner = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(spinner.color, tokens.textPrimary);
        expect(spinner.color, isNot(tokens.surface));
      }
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

  group('Semantics labels', () {
    testWidgets('buttons, cards and header buttons announce their label once',
        (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              AppHeader(
                title: 'Settings',
                onBack: () {},
                trailing: AppHeaderIconButton(
                  icon: Icons.refresh,
                  tooltip: 'Refresh',
                  onPressed: () {},
                ),
              ),
              AppPrimaryButton(label: 'Send', onPressed: () {}),
              AppSecondaryButton(label: 'Receive', onPressed: () {}),
              AppCard(
                semanticLabel: 'Language, English',
                onTap: () {},
                child: const Column(
                  children: [Text('Language'), Text('English')],
                ),
              ),
            ],
          ),
        ),
      );

      // Exactly one node carries each label, and it is tappable.
      for (final label in ['Send', 'Receive', 'Language, English', 'Refresh']) {
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.label, label);
        expect(
          node.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
          reason: '"$label" must stay activatable by screen readers',
        );
      }
      expect(find.bySemanticsLabel(RegExp('Language')), findsOneWidget);

      handle.dispose();
    });
  });

  group('AppSnackBar foreground', () {
    Future<Color?> shownTextColor(
      WidgetTester tester,
      ThemeData theme,
      void Function(BuildContext) show,
      String message,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => show(context),
              child: const Text('Show'),
            ),
          ),
          theme: theme,
        ),
      );
      // MaterialApp animates between themes; wait for the new tokens.
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show'));
      await tester.pump();
      final color = tester.widget<Text>(find.text(message)).style?.color;
      // Let the snackbar time out and finish leaving, so the next theme
      // starts with none on screen.
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      return color;
    }

    const dark = Color(0xFF111827);

    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final (hi, lo) = la > lb ? (la, lb) : (lb, la);
      return (hi + 0.05) / (lo + 0.05);
    }

    testWidgets(
        'success picks a readable foreground for each theme\'s green (#193)',
        (tester) async {
      // Pizza Day's basil green (#3F6A1E) is dark: the old fixed dark text
      // gave 2.78:1 there. Every other theme keeps the dark foreground.
      final expected = <(String, ThemeData, AppTokens, Color)>[
        ('chispa', chispaTheme(), chispaTokens, dark),
        ('light', lightTheme(), lightTokens, dark),
        ('dark', darkTheme(), darkTokens, dark),
        ('pizzaDay', pizzaDayTheme(), pizzaDayTokens, Colors.white),
      ];
      for (final (name, theme, tokens, expectedColor) in expected) {
        final color = await shownTextColor(
          tester,
          theme,
          (c) => AppSnackBar.showSuccess(c, 'Saved'),
          'Saved',
        );
        expect(color, expectedColor, reason: '$name theme');
        expect(
          contrast(color!, tokens.statusHealthy),
          greaterThanOrEqualTo(4.5),
          reason: '$name theme',
        );
      }
    });

    testWidgets('error uses dark text only where the red is too light',
        (tester) async {
      final expected = <(String, ThemeData, Color)>[
        ('chispa', chispaTheme(), Colors.white),
        ('light', lightTheme(), Colors.white),
        ('pizzaDay', pizzaDayTheme(), Colors.white),
        ('dark', darkTheme(), dark),
      ];
      for (final (name, theme, expectedColor) in expected) {
        final color = await shownTextColor(
          tester,
          theme,
          (c) => AppSnackBar.showError(c, 'Boom'),
          'Boom',
        );
        expect(color, expectedColor, reason: '$name theme');
      }
    });

    testWidgets('info keeps white text in every theme', (tester) async {
      for (final theme in [
        chispaTheme(),
        lightTheme(),
        darkTheme(),
        pizzaDayTheme(),
      ]) {
        final color = await shownTextColor(
          tester,
          theme,
          (c) => AppSnackBar.showInfo(c, 'Heads up'),
          'Heads up',
        );
        expect(color, Colors.white);
      }
    });

    testWidgets('backgrounds are opaque', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => AppSnackBar.showError(context, 'Boom'),
              child: const Text('Show'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show'));
      await tester.pump();
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.backgroundColor!.a, 1.0);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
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
