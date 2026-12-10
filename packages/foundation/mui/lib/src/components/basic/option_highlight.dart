import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerEvent;
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:mui/mui.dart';

// Options in one focus scope share a pointer highlight. Keyboard navigation
// hands the highlight back to focus even if the pointer has not moved.
class _HoveredOption extends ValueNotifier<Object?> {
  _HoveredOption() : super(null);

  static final _scopes = Expando<_HoveredOption>();

  static _HoveredOption of(BuildContext context) =>
      _scopes[FocusScope.of(context)] ??= _HoveredOption();

  void enter(Object id) {
    if (value == null) FocusManager.instance.addEarlyKeyEventHandler(_key);
    value = id;
  }

  void exit(Object id) {
    if (value != id) return;
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    value = null;
  }

  KeyEventResult _key(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey != LogicalKeyboardKey.enter &&
        event.logicalKey != LogicalKeyboardKey.numpadEnter &&
        event.logicalKey != LogicalKeyboardKey.space &&
        value != null) {
      exit(value!);
    }
    return KeyEventResult.ignored;
  }
}

/// Shares a menu or picker option's highlight with its text and accessories.
class _OptionHighlightScope extends InheritedWidget {
  const _OptionHighlightScope({
    required this.highlighted,
    required super.child,
  });

  final bool highlighted;

  @override
  bool updateShouldNotify(_OptionHighlightScope oldWidget) =>
      highlighted != oldWidget.highlighted;
}

@internal
class OptionHighlight extends StatefulWidget {
  const OptionHighlight({
    super.key,
    required this.enabled,
    this.highlighted,
    this.focusNode,
    required this.child,
  });

  static bool? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_OptionHighlightScope>()
      ?.highlighted;

  final bool enabled;
  final bool? highlighted;
  final FocusNode? focusNode;
  final Widget child;

  @override
  State<OptionHighlight> createState() => _OptionHighlightState();
}

class _OptionHighlightState extends State<OptionHighlight> {
  final _id = Object();
  late _HoveredOption _hover;
  bool _focused = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hover = _HoveredOption.of(context);
  }

  @override
  void deactivate() {
    // MouseRegion does not send an exit when a hovered row is removed.
    final hover = _hover;
    if (hover.value == _id) {
      WidgetsBinding.instance.addPostFrameCallback((_) => hover.exit(_id));
    }
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    final input = MInputScope.maybeOf(context);
    final focus = (input?.focusVisible ?? false) && _focused;
    final usesMouse = input?.pointerKind != MPointerKind.touch;
    void hover(PointerEvent event) {
      if (widget.enabled &&
          widget.highlighted == null &&
          event.kind == PointerDeviceKind.mouse) {
        final node = widget.focusNode;
        if (node != null && !node.hasFocus) node.requestFocus();
        _hover.enter(_id);
      }
    }

    return MouseRegion(
      onHover: hover,
      onExit: (_) => _hover.exit(_id),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (value) => setState(() => _focused = value),
        child: ValueListenableBuilder<Object?>(
          valueListenable: _hover,
          child: widget.child,
          builder: (_, hovered, child) => _OptionHighlightScope(
            highlighted:
                widget.enabled &&
                (widget.highlighted ??
                    (!usesMouse || hovered == null ? focus : hovered == _id)),
            child: child!,
          ),
        ),
      ),
    );
  }
}

/// A picker reserves a mark on every row. Only the checked value gets ink
/// in the accent text color, or in the contrast color on a solid highlight.
@internal
class OptionMark extends StatelessWidget {
  const OptionMark({super.key, required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final highlighted = OptionHighlight.of(context) == true;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 22,
        child: selected
            ? Icon(
                LucideIcons.check,
                size: 20,
                color: highlighted ? colors.onAccent : colors.accentText,
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: highlighted ? colors.onAccent : colors.border,
                  ),
                ),
              ),
      ),
    );
  }
}
