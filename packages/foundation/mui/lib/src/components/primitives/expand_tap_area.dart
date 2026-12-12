import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:mui/mui.dart';

class MHitTarget extends SingleChildRenderObjectWidget {
  const MHitTarget({
    super.key,
    super.child,
    required this.onTap,
    required this.tapPadding,
  });

  final VoidCallback onTap;
  final EdgeInsets tapPadding;

  @override
  RenderObject createRenderObject(BuildContext context) => _ExpandTapRenderBox(
    onTap: onTap,
    tapPadding: tapPadding,
    scoped: MInputScope.isScoped(context),
    gestureSettings: MediaQuery.maybeGestureSettingsOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    renderObject as _ExpandTapRenderBox;
    renderObject
      ..scoped = MInputScope.isScoped(context)
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..tapPadding = tapPadding
      ..onTap = onTap;
  }
}

class _ExpandTapRenderBox extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _ExpandTapRenderBox({
    required this.onTap,
    required this.tapPadding,
    required this.scoped,
    DeviceGestureSettings? gestureSettings,
  }) {
    _tapRecognizer = TapGestureRecognizer(debugOwner: this)
      ..gestureSettings = gestureSettings
      ..onTapUp = _handleTapUp;
  }

  bool scoped;
  VoidCallback onTap;
  EdgeInsets tapPadding;
  late final TapGestureRecognizer _tapRecognizer;

  set gestureSettings(DeviceGestureSettings? value) {
    _tapRecognizer.gestureSettings = value;
  }

  Rect get _expandRect => Rect.fromLTWH(
    -tapPadding.left,
    -tapPadding.top,
    size.width + tapPadding.left + tapPadding.right,
    size.height + tapPadding.top + tapPadding.bottom,
  );

  void _handleTapUp(TapUpDetails details) {
    if (size.isEmpty) return;
    final local = globalToLocal(details.globalPosition);
    final isPointer =
        details.kind == PointerDeviceKind.mouse ||
        details.kind == PointerDeviceKind.trackpad;
    final bounds = scoped && isPointer ? (Offset.zero & size) : _expandRect;
    if (bounds.contains(local)) {
      onTap();
    }
  }

  @override
  void dispose() {
    _tapRecognizer.dispose();
    super.dispose();
  }

  @override
  void performLayout() {
    final box = child;
    if (box == null) {
      size = constraints.smallest;
      return;
    }
    box.layout(constraints, parentUsesSize: true);
    size = box.size;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final box = child;
    if (box != null) {
      final childParentData = box.parentData! as BoxParentData;
      context.paintChild(box, childParentData.offset + offset);
    }
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is! PointerDownEvent) return;
    if (scoped &&
        !size.contains(entry.localPosition) &&
        (event.kind == PointerDeviceKind.mouse ||
            event.kind == PointerDeviceKind.trackpad)) {
      return;
    }
    _tapRecognizer.addPointer(event);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final box = child;
    if (box == null) return false;
    final parentData = box.parentData! as BoxParentData;
    return box.hitTest(result, position: position - parentData.offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.isEmpty || !_expandRect.contains(position)) return false;
    if (scoped && !size.contains(position)) {
      result.add(BoxHitTestEntry(this, position));
      return false;
    }
    final hitTarget =
        hitTestChildren(result, position: position) || hitTestSelf(position);
    if (hitTarget) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}
