import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerEvent;
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:mui/mui.dart';

// Options in one focus scope share a highlight; the keyboard takes it back.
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

@internal
class OptionHighlight extends StatefulWidget {
  const OptionHighlight({
    super.key,
    required this.enabled,
    this.highlighted,
    required this.builder,
  });

  final bool enabled;
  final bool? highlighted;
  final Widget Function(BuildContext, bool) builder;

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
          builder: (context, hovered, _) => widget.builder(
            context,
            widget.enabled &&
                (widget.highlighted ??
                    (!usesMouse || hovered == null ? focus : hovered == _id)),
          ),
        ),
      ),
    );
  }
}
