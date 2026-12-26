import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/core/utils/transaction_date_formatter.dart';
import 'package:lachispa/l10n/generated/app_localizations.dart';

Future<BuildContext> _pumpContext(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  testWidgets('formats same-day transactions with local time',
      (tester) async {
    final context = await _pumpContext(tester);
    final now = DateTime(2026, 12, 21, 10, 0);

    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 21, 8, 5),
        now: now,
      ),
      'Today 08:05',
    );
  });

  testWidgets('uses calendar days across midnight instead of 24h blocks',
      (tester) async {
    final context = await _pumpContext(tester);

    // 23:30 yesterday seen at 00:30 today is only 1 hour apart, but belongs
    // to the previous calendar day.
    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 20, 23, 30),
        now: DateTime(2026, 12, 21, 0, 30),
      ),
      'Yesterday 23:30',
    );
  });

  testWidgets('uses localized plurals for 2 to 6 days ago', (tester) async {
    final context = await _pumpContext(tester);
    final now = DateTime(2026, 12, 21, 10, 0);

    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 19, 12, 0),
        now: now,
      ),
      '2 days ago',
    );
    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 18, 12, 0),
        now: now,
      ),
      '3 days ago',
    );
    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 15, 12, 0),
        now: now,
      ),
      '6 days ago',
    );
  });

  testWidgets('falls back to a numeric date at 7 days or older',
      (tester) async {
    final context = await _pumpContext(tester);
    final now = DateTime(2026, 12, 21, 10, 0);

    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 14, 12, 0),
        now: now,
      ),
      '14/12/2026',
    );
  });

  testWidgets('converts UTC timestamps to local time before formatting',
      (tester) async {
    final context = await _pumpContext(tester);
    final nowLocal = DateTime(2026, 12, 21, 12, 0);
    final timestampLocal = DateTime(2026, 12, 20, 23, 30);

    expect(
      formatTransactionDate(
        context,
        timestampLocal.toUtc(),
        now: nowLocal.toUtc(),
      ),
      equals(
        formatTransactionDate(
          context,
          timestampLocal,
          now: nowLocal,
        ),
      ),
    );
  });

  testWidgets('uses the active locale for relative labels', (tester) async {
    final context = await _pumpContext(tester, locale: const Locale('es'));
    final now = DateTime(2026, 12, 21, 10, 0);

    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 20, 23, 30),
        now: DateTime(2026, 12, 21, 0, 30),
      ),
      'Ayer 23:30',
    );
    expect(
      formatTransactionDate(
        context,
        DateTime(2026, 12, 18, 12, 0),
        now: now,
      ),
      'Hace 3 días',
    );
  });
}
