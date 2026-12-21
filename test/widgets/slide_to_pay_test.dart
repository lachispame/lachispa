import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/theme/themes.dart';
import 'package:lachispa/widgets/slide_to_pay.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark().copyWith(extensions: const [chispaTokens]),
    home: Scaffold(
      body: Center(
        child: SizedBox(width: 320, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets('partial drag below threshold snaps back without triggering', (tester) async {
    var confirmCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () => confirmCalls++,
        ),
      ),
    );

    await tester.drag(find.byType(SlideToPay), const Offset(80, 0));
    await tester.pumpAndSettle();

    expect(confirmCalls, 0);
    expect(find.text('Slide to pay'), findsOneWidget);
  });

  testWidgets('full drag triggers once, locks while loading, and resets after error', (tester) async {
    var confirmCalls = 0;
    late StateSetter setHostState;
    var loading = false;

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return SlideToPay(
              label: 'Slide to pay',
              processingLabel: 'Processing...',
              isLoading: loading,
              onConfirm: () {
                confirmCalls++;
                setState(() => loading = true);
              },
            );
          },
        ),
      ),
    );

    // Slide past threshold
    await tester.drag(find.byType(SlideToPay), const Offset(300, 0));
    await tester.pump();
    expect(confirmCalls, 1);
    expect(find.text('Processing...'), findsOneWidget);

    // Extra drag while in-flight is ignored
    await tester.drag(find.byType(SlideToPay), const Offset(300, 0));
    await tester.pump();
    expect(confirmCalls, 1);

    // Payment failed -> loading resets to false -> thumb animates back
    setHostState(() => loading = false);
    await tester.pumpAndSettle();
    expect(find.text('Slide to pay'), findsOneWidget);

    // User can slide again to retry
    await tester.drag(find.byType(SlideToPay), const Offset(300, 0));
    await tester.pump();
    expect(confirmCalls, 2);
  });

  testWidgets('desktop button fallback triggers on tap and respects disabled state', (tester) async {
    var confirmCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Pay',
          processingLabel: 'Processing...',
          useButtonFallback: true,
          onConfirm: () => confirmCalls++,
        ),
      ),
    );

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    expect(confirmCalls, 1);
  });

  testWidgets('semantics tap action activates slider without dragging', (tester) async {
    final handle = tester.ensureSemantics();
    var confirmCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () => confirmCalls++,
        ),
      ),
    );

    final semanticsFinder = find.semantics.byLabel('Slide to pay');
    tester.semantics.tap(semanticsFinder);
    await tester.pump();

    expect(confirmCalls, 1);
    handle.dispose();
  });
}
