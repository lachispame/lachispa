import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Stacks [top] over [bottom] and tells [bottom] how much of [minHeight] is
/// left once [top] has taken its natural height.
///
/// [bottom] is laid out with that remainder as its maximum height, so a
/// [LayoutBuilder] there can decide how much content fits. When both children
/// are shorter than [minHeight] they are centered as a group; when [top] alone
/// is taller, the layout grows past [minHeight] so a scroll view around it can
/// still reach everything.
class RemainingHeightLayout extends MultiChildRenderObjectWidget {
  RemainingHeightLayout({
    super.key,
    required this.minHeight,
    required Widget top,
    required Widget bottom,
  }) : super(children: [top, bottom]);

  final double minHeight;

  @override
  RenderRemainingHeightLayout createRenderObject(BuildContext context) {
    return RenderRemainingHeightLayout(minHeight: minHeight);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderRemainingHeightLayout renderObject,
  ) {
    renderObject.minHeight = minHeight;
  }
}

class _RemainingHeightParentData extends ContainerBoxParentData<RenderBox> {}

class RenderRemainingHeightLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RemainingHeightParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RemainingHeightParentData> {
  RenderRemainingHeightLayout({required double minHeight})
    : _minHeight = minHeight;

  double get minHeight => _minHeight;
  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RemainingHeightParentData) {
      child.parentData = _RemainingHeightParentData();
    }
  }

  @override
  void performLayout() {
    final top = firstChild!;
    final bottom = childAfter(top)!;
    final width = constraints.maxWidth;

    top.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    final remaining = math.max(0.0, minHeight - top.size.height);
    bottom.layout(
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: remaining),
      parentUsesSize: true,
    );

    final contentHeight = top.size.height + bottom.size.height;
    final height = math.max(minHeight, contentHeight);
    final offset = (height - contentHeight) / 2;
    (top.parentData! as _RemainingHeightParentData).offset = Offset(0, offset);
    (bottom.parentData! as _RemainingHeightParentData).offset = Offset(
      0,
      offset + top.size.height,
    );

    size = constraints.constrain(Size(width, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }
}
