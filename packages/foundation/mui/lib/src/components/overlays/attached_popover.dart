import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

/// A non-modal panel above the leading edge of [child]. Use [controller] to
/// toggle it from the trigger and to hide it after choosing an option.
/// Give the composer's [MField.groupId] the same controller to keep keyboard
/// focus when clicking the trigger or options. Tab can still enter the panel.
class MAttachedPopover extends StatelessWidget {
  const MAttachedPopover({
    super.key,
    required this.controller,
    required this.child,
    required this.width,
    required this.builder,
    this.groupId,
    this.maxHeight = 400,
    this.footer,
  }) : assert(width > 0),
       assert(maxHeight > 0);

  final OverlayPortalController controller;

  /// Shared with [MField.groupId] when multiple triggers serve one editor.
  /// Defaults to [controller].
  final Object? groupId;
  final Widget child;
  final double width;
  final double maxHeight;

  /// Receives a bounded height. Use a shrink-wrapped list for variable content.
  final WidgetBuilder builder;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => MPointerFocus(
    enabled: false,
    child: OverlayPortal.overlayChildLayoutBuilder(
      controller: controller,
      overlayChildBuilder: _panel,
      child: TapRegion(
        groupId: (MAttachedPopover, controller),
        child: TextFieldTapRegion(groupId: groupId ?? controller, child: child),
      ),
    ),
  );

  Widget _panel(BuildContext context, OverlayChildLayoutInfo info) {
    final anchor = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final bounds =
        (MediaQuery.paddingOf(context) +
                MediaQuery.viewInsetsOf(context) +
                const EdgeInsets.all(12))
            .deflateRect(Offset.zero & info.overlaySize);
    final w = math.min(width, bounds.width);
    final bottom = math.min(anchor.top - 6, bounds.bottom);
    final height = math.min(maxHeight, bottom - bounds.top);
    if (w <= 0 || height <= 0) return const SizedBox.shrink();
    final left = Directionality.of(context) == .rtl
        ? anchor.right - w
        : anchor.left;
    return Padding(
      padding: EdgeInsets.only(
        left: left.clamp(bounds.left, math.max(bounds.left, bounds.right - w)),
        bottom: info.overlaySize.height - bottom,
      ),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: TapRegion(
          groupId: (MAttachedPopover, controller),
          onTapOutside: (_) => controller.hide(),
          child: TextFieldTapRegion(
            groupId: groupId ?? controller,
            child: _DismissOnEscape(
              controller: controller,
              child: ConstrainedBox(
                constraints: BoxConstraints.tightFor(width: w)
                    .copyWith(maxHeight: height),
                child: MSurface.floating(
                  radius: context.theme.containerRadius(.modal),
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [
                      Flexible(child: Builder(builder: builder)),
                      if (footer case final bottomBar?) ...[
                        const MDivider(),
                        bottomBar,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// The focus may be in a sibling text field, outside the panel's shortcut tree.
class _DismissOnEscape extends StatefulWidget {
  const _DismissOnEscape({required this.controller, required this.child});
  final OverlayPortalController controller;
  final Widget child;

  @override
  State<_DismissOnEscape> createState() => _DismissOnEscapeState();
}

class _DismissOnEscapeState extends State<_DismissOnEscape> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_key);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    super.dispose();
  }

  KeyEventResult _key(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    final composing = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>()
        ?.widget
        .controller
        .value
        .composing;
    if (composing != null && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    widget.controller.hide();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
