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
          onConfirm: () async => belowCalls++,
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
          onConfirm: () async => aboveCalls++,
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
              onConfirm: () async {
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
          onConfirm: () async => confirmCalls++,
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
          onConfirm: () async => disabledCalls++,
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
          onConfirm: () async => enterCalls++,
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
          onConfirm: () async => spaceCalls++,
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
          onConfirm: () async => disabledCalls++,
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
          onConfirm: () async => confirmCalls++,
        ),
      ),
    );

    final semanticsFinder = find.semantics.byLabel('Slide to pay');
    tester.semantics.tap(semanticsFinder);
    await tester.pump();

    expect(confirmCalls, 1);
    handle.dispose();
  });

  testWidgets('does not confirm until the thumb is released past the threshold', (tester) async {
    var confirmCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () async => confirmCalls++,
        ),
      ),
    );

    final start = tester.getTopLeft(find.byType(SlideToPay)) + const Offset(30, 30);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(230, 0));
    await tester.pump();

    // Finger still down past the threshold: nothing is sent yet.
    expect(confirmCalls, 0);

    // Dragging back and releasing cancels.
    await gesture.moveBy(const Offset(-200, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(confirmCalls, 0);
    expect(find.text('Slide to pay'), findsOneWidget);

    // Releasing past the threshold confirms.
    final second = await tester.startGesture(start);
    await second.moveBy(const Offset(30, 0));
    await second.moveBy(const Offset(230, 0));
    await second.up();
    await tester.pump();
    expect(confirmCalls, 1);
  });

  testWidgets('does not confirm when the system cancels the pointer past the threshold', (tester) async {
    var confirmCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () async => confirmCalls++,
        ),
      ),
    );

    final start = tester.getTopLeft(find.byType(SlideToPay)) + const Offset(30, 30);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(230, 0));
    await gesture.cancel();
    await tester.pumpAndSettle();

    expect(confirmCalls, 0);
    expect(find.text('Slide to pay'), findsOneWidget);

    // A real release afterwards still confirms.
    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pump();
    expect(confirmCalls, 1);
  });

  testWidgets('unlocks and reports the error when onConfirm throws', (tester) async {
    var confirmCalls = 0;
    await tester.pumpWidget(
      _wrap(
        SlideToPay(
          label: 'Slide to pay',
          processingLabel: 'Processing...',
          onConfirm: () async {
            confirmCalls++;
            throw StateError('boom');
          },
        ),
      ),
    );

    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isA<StateError>());
    expect(find.text('Slide to pay'), findsOneWidget);

    await tester.drag(find.byType(SlideToPay), const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isA<StateError>());
    expect(confirmCalls, 2);
  });

  testWidgets('returns the thumb when disabled in the middle of a drag', (tester) async {
    late StateSetter setHostState;
    var disabled = false;
    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return SlideToPay(
              label: 'Slide to pay',
              processingLabel: 'Processing...',
              disabledLabel: 'Expired',
              isDisabled: disabled,
              onConfirm: () async {},
            );
          },
        ),
      ),
    );

    final trackLeft = tester.getTopLeft(find.byType(SlideToPay)).dx;
    final gesture = await tester.startGesture(
      tester.getTopLeft(find.byType(SlideToPay)) + const Offset(30, 30),
    );
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.byIcon(Icons.arrow_forward_rounded)).dx,
        greaterThan(trackLeft + 100));

    setHostState(() => disabled = true);
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Expired'), findsOneWidget);
    expect(tester.getTopLeft(find.byIcon(Icons.block)).dx,
        lessThan(trackLeft + 30));
  });

  testWidgets('button fallback keeps the processing row legible in every theme', (tester) async {
    for (final tokens in const [chispaTokens, lightTokens, darkTokens, pizzaDayTokens]) {
      await tester.pumpWidget(
        MaterialApp(
          // Fresh app per theme: MaterialApp animates theme changes otherwise.
          key: ValueKey(tokens),
          theme: ThemeData(useMaterial3: true).copyWith(extensions: [tokens]),
          home: Scaffold(
            body: SlideToPay(
              label: 'Pay',
              processingLabel: 'Processing...',
              useButtonFallback: true,
              isLoading: true,
              onConfirm: () async {},
            ),
          ),
        ),
      );

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
      expect(
        button.style!.backgroundColor!.resolve({WidgetState.disabled}),
        tokens.accentSolid,
      );
      expect(
        tester.widget<Text>(find.text('Processing...')).style!.color,
        tokens.accentForeground,
      );
    }
  });
}
