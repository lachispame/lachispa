import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachispa/widgets/remaining_height_layout.dart';

void main() {
  Future<double?> pump(
    WidgetTester tester, {
    required double topHeight,
    required double bottomHeight,
  }) async {
    double? offered;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            child: RemainingHeightLayout(
              minHeight: 400,
              top: SizedBox(key: const Key('top'), height: topHeight),
              bottom: LayoutBuilder(
                builder: (context, constraints) {
                  offered = constraints.maxHeight;
                  return SizedBox(
                    key: const Key('bottom'),
                    height: bottomHeight,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    return offered;
  }

  testWidgets('offers the bottom child the height the top child leaves',
      (tester) async {
    final offered = await pump(tester, topHeight: 150, bottomHeight: 250);

    expect(offered, 250);
    expect(tester.getRect(find.byKey(const Key('top'))).top, 0);
    expect(tester.getRect(find.byKey(const Key('bottom'))).top, 150);
    expect(tester.getSize(find.byType(RemainingHeightLayout)).height, 400);
  });

  testWidgets('centers both children when they are shorter than minHeight',
      (tester) async {
    await pump(tester, topHeight: 100, bottomHeight: 100);

    expect(tester.getRect(find.byKey(const Key('top'))).top, 100);
    expect(tester.getRect(find.byKey(const Key('bottom'))).bottom, 300);
  });

  testWidgets('grows past minHeight when the top child alone is taller',
      (tester) async {
    final offered = await pump(tester, topHeight: 500, bottomHeight: 0);

    expect(offered, 0);
    expect(tester.getSize(find.byType(RemainingHeightLayout)).height, 500);
  });
}
