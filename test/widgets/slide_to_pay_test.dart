import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  testWidgets('drags just below and above 85% threshold behave accurately', (tester) async {
    var belowCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () => belowCalls++,
        ),
      ),
    );

    // 320px track, 52px thumb, 8px padding => 260px maxTravel.
    // 210px (~81%) must not trigger and must snap back.
    await tester.drag(find.byType(SlideToPay), const Offset(210, 0));
    await tester.pumpAndSettle();

    expect(belowCalls, 0);
    expect(find.text('Slide to pay'), findsOneWidget);

    // Fresh widget: 230px (~88%) must trigger.
    var aboveCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          key: const ValueKey('above-threshold'),
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () => aboveCalls++,
        ),
      ),
    );

    await tester.drag(find.byType(SlideToPay), const Offset(230, 0));
    await tester.pump();
    expect(aboveCalls, 1);
  });

  testWidgets('full drag triggers once, locks while loading and resetting, then allows retry', (tester) async {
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
    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pump();
    expect(confirmCalls, 1);
    expect(find.text('Processing...'), findsOneWidget);

    // Extra drag while in-flight is ignored
    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pump();
    expect(confirmCalls, 1);

    // Payment failed -> loading resets to false -> thumb begins animating back.
    // Short drag mid-reset must be ignored until thumb reaches 0.
    setHostState(() => loading = false);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.drag(find.byType(SlideToPay), const Offset(40, 0));
    await tester.pump();
    expect(confirmCalls, 1);

    // Finish reset animation -> user can slide again to retry
    await tester.pumpAndSettle();
    expect(find.text('Slide to pay'), findsOneWidget);

    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pump();
    expect(confirmCalls, 2);
  });

  testWidgets('resets when async onConfirm rejects without a loading frame', (tester) async {
    var confirmCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () async {
            // Simulates synchronous validation / expired invoice returning
            // without ever setting isLoading = true on a rendered frame.
            confirmCalls++;
          },
        ),
      ),
    );

    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(confirmCalls, 1);
    expect(find.text('Slide to pay'), findsOneWidget);

    // Slider is unlocked again and accepts a fresh attempt
    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pumpAndSettle();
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

    // Disabled fallback button must not trigger onConfirm
    var disabledCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          key: const ValueKey('disabled-fallback'),
          label: 'Pay',
          processingLabel: 'Processing...',
          useButtonFallback: true,
          isDisabled: true,
          onConfirm: () => disabledCalls++,
        ),
      ),
    );

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();
    expect(disabledCalls, 0);
  });

  testWidgets('keyboard focus activates slider with Enter and Space when enabled', (tester) async {
    var enterCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () => enterCalls++,
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(enterCalls, 1);

    // Fresh slider activated with Space
    var spaceCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          key: const ValueKey('space-slider'),
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () => spaceCalls++,
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(spaceCalls, 1);

    // Disabled slider ignores keyboard activation
    var disabledCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          key: const ValueKey('disabled-slider'),
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          isDisabled: true,
          onConfirm: () => disabledCalls++,
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(disabledCalls, 0);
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
