import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class _ComposingIntent extends Intent {
  const _ComposingIntent();
}

class _ComposingAction extends Action<_ComposingIntent> {
  _ComposingAction(this.isComposing);
  final bool Function() isComposing;

  @override
  bool isEnabled(_ComposingIntent intent) => isComposing();
  @override
  bool consumesKey(_ComposingIntent intent) => false;
  @override
  Object? invoke(_ComposingIntent intent) => null;
}

/// Gives the platform IME the first opportunity to handle composition keys.
class MComposingScope extends StatelessWidget {
  const MComposingScope({
    super.key,
    required this.isComposing,
    required this.child,
  });
  final bool Function() isComposing;
  final Widget child;

  static final _shortcuts = <ShortcutActivator, Intent>{
    for (final key in const [
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.delete,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.pageUp,
      LogicalKeyboardKey.pageDown,
    ])
      for (final shift in [false, true])
        for (final alt in [false, true])
          SingleActivator(key, shift: shift, alt: alt):
              const _ComposingIntent(),
  };

  @override
  Widget build(BuildContext context) {
    // macOS and Linux offer keys to Flutter before the native IME.
    if (defaultTargetPlatform != TargetPlatform.macOS &&
        defaultTargetPlatform != TargetPlatform.linux) {
      return child;
    }
    return Shortcuts(
      shortcuts: _shortcuts,
      child: Actions(
        actions: {_ComposingIntent: _ComposingAction(isComposing)},
        child: child,
      ),
    );
  }
}
