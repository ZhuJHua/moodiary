import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

abstract final class MKeys {
  static SingleActivator primary(
    LogicalKeyboardKey key, {
    bool shift = false,
    bool alt = false,
  }) {
    final apple = _apple(defaultTargetPlatform);
    return SingleActivator(
      key,
      control: !apple,
      meta: apple,
      shift: shift,
      alt: alt,
    );
  }

  static SingleActivator plain(LogicalKeyboardKey key) {
    assert(_plainCommandKey(key) || key == LogicalKeyboardKey.escape);
    return SingleActivator(key);
  }
}

bool _apple(TargetPlatform platform) =>
    platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;

bool _plainCommandKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.delete ||
    (key.keyId >= LogicalKeyboardKey.f1.keyId &&
        key.keyId <= LogicalKeyboardKey.f12.keyId);

typedef _Chord = ({
  bool meta,
  bool control,
  bool shift,
  bool alt,
  List<LogicalKeyboardKey> keys,
});

_Chord? _chord(ShortcutActivator activator) {
  if (activator is SingleActivator) {
    return (
      meta: activator.meta,
      control: activator.control,
      shift: activator.shift,
      alt: activator.alt,
      keys: [activator.trigger],
    );
  }
  if (activator is LogicalKeySet) {
    final keys = LogicalKeyboardKey.collapseSynonyms(activator.keys);
    return (
      meta: keys.remove(LogicalKeyboardKey.meta),
      control: keys.remove(LogicalKeyboardKey.control),
      shift: keys.remove(LogicalKeyboardKey.shift),
      alt: keys.remove(LogicalKeyboardKey.alt),
      keys: keys.toList(),
    );
  }
  return null;
}

bool _windowActivator(ShortcutActivator activator) {
  if (activator is CharacterActivator) {
    return activator.meta || activator.control || activator.alt;
  }
  final chord = _chord(activator);
  if (chord == null || chord.keys.isEmpty) return false;
  return chord.meta ||
      chord.control ||
      chord.alt ||
      (chord.keys.length == 1 &&
          (_plainCommandKey(chord.keys.single) ||
              (chord.shift &&
                  chord.keys.single == LogicalKeyboardKey.backspace)));
}

class MCommand {
  const MCommand({
    required this.id,
    required this.label,
    this.activator,
    required this.onInvoke,
    this.enabled = true,
  });

  final String id;
  final String label;
  final ShortcutActivator? activator;
  final VoidCallback onInvoke;
  final bool enabled;
}

class _CommandIntent extends Intent {
  const _CommandIntent(this.command);
  final MCommand command;
}

class _CommandAction extends ContextAction<_CommandIntent> {
  _CommandAction(this.commands);
  final Map<String, MCommand> commands;

  @override
  bool isEnabled(_CommandIntent intent, [BuildContext? context]) {
    final command = intent.command;
    if (!identical(commands[command.id], command) || !command.enabled) {
      return false;
    }
    final triggers = command.activator?.triggers;
    final deletesText =
        triggers != null &&
        (triggers.contains(LogicalKeyboardKey.delete) ||
            triggers.contains(LogicalKeyboardKey.backspace));
    return !deletesText ||
        context?.findAncestorStateOfType<EditableTextState>() == null;
  }

  @override
  void invoke(_CommandIntent intent, [BuildContext? context]) =>
      intent.command.onInvoke();
}

class _CommandScope extends InheritedWidget {
  const _CommandScope({
    required this.root,
    required this.focusScope,
    required this.commands,
    required super.child,
  });
  final bool root;
  final FocusScopeNode focusScope;
  final Map<String, MCommand> commands;

  @override
  bool updateShouldNotify(_CommandScope oldWidget) =>
      focusScope != oldWidget.focusScope ||
      !mapEquals(commands, oldWidget.commands);
}

class MShortcuts extends StatefulWidget {
  const MShortcuts({super.key, required this.commands, required this.child})
    : _root = false;

  const MShortcuts.root({
    super.key,
    this.commands = const [],
    required this.child,
  }) : _root = true;

  final List<MCommand> commands;
  final Widget child;
  final bool _root;

  @override
  State<MShortcuts> createState() => _MShortcutsState();

  static MCommand? lookup(BuildContext context, String id) =>
      context.dependOnInheritedWidgetOfExactType<_CommandScope>()?.commands[id];

  static String labelOf(
    ShortcutActivator activator, {
    TargetPlatform? platform,
  }) {
    final apple = _apple(platform ?? defaultTargetPlatform);
    final chord = _chord(activator);
    final character = activator is CharacterActivator ? activator : null;
    final keys =
        chord?.keys ?? activator.triggers ?? const <LogicalKeyboardKey>[];
    return [
      if (chord?.control ?? character?.control ?? false) apple ? '⌃' : 'Ctrl',
      if (chord?.alt ?? character?.alt ?? false) apple ? '⌥' : 'Alt',
      if (chord?.meta ?? character?.meta ?? false) apple ? '⌘' : 'Meta',
      if (chord?.shift ?? false) apple ? '⇧' : 'Shift',
      if (character != null)
        character.character.toUpperCase()
      else
        for (final key in keys)
          apple && key == LogicalKeyboardKey.backspace ? '⌫' : key.keyLabel,
    ].join(apple ? '' : '+');
  }
}

class _MShortcutsState extends State<MShortcuts> {
  var _bindings = <ShortcutActivator, Intent>{};
  var _commands = <String, MCommand>{};
  bool _outermost = false;

  /// Late handlers all run, whatever the others return.
  static KeyEvent? _handledEvent;

  @override
  void initState() {
    super.initState();
    if (!widget._root) {
      FocusManager.instance.addLateKeyEventHandler(_unfocusedKey);
    }
  }

  @override
  void dispose() {
    if (!widget._root) {
      FocusManager.instance.removeLateKeyEventHandler(_unfocusedKey);
    }
    super.dispose();
  }

  /// Until something on the page takes focus, the route's scope holds it and
  /// key events never pass through the [Shortcuts] below.
  KeyEventResult _unfocusedKey(KeyEvent event) {
    if (!_outermost ||
        event is KeyUpEvent ||
        identical(event, _handledEvent) ||
        !TickerMode.valuesOf(context).enabled) {
      return .ignored;
    }
    final scope = FocusScope.of(context, createDependency: false);
    if (FocusManager.instance.primaryFocus != scope) return .ignored;
    // A hidden tab stays mounted under an ExcludeFocus.
    FocusNode? node = Focus.maybeOf(
      context,
      scopeOk: true,
      createDependency: false,
    );
    for (; node != null && node != scope; node = node.parent) {
      if (!node.descendantsAreFocusable) return .ignored;
    }
    for (final MapEntry(key: activator, value: intent) in _bindings.entries) {
      if (intent is! _CommandIntent ||
          !activator.accepts(event, HardwareKeyboard.instance)) {
        continue;
      }
      final action = _CommandAction(_commands);
      if (!action.isEnabled(intent)) return .ignored;
      _handledEvent = event;
      action.invoke(intent);
      return .handled;
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    final inherited = context
        .dependOnInheritedWidgetOfExactType<_CommandScope>();
    final focusScope = FocusScope.of(context, createDependency: false);
    _outermost =
        inherited == null ||
        inherited.root ||
        inherited.focusScope != focusScope;
    final commands = widget.commands;
    final effective = {
      ...?inherited?.commands,
      for (final command in commands) command.id: command,
    };
    final bindings = <ShortcutActivator, Intent>{};
    if (widget._root && defaultTargetPlatform == TargetPlatform.macOS) {
      bindings[const SingleActivator(LogicalKeyboardKey.period, meta: true)] =
          const DismissIntent();
    }
    for (final command in commands) {
      final activator = command.activator;
      if (activator == null) continue;
      if (defaultTargetPlatform == TargetPlatform.macOS &&
          _isCommandPeriod(activator)) {
        bindings[activator] = const DismissIntent();
        continue;
      }
      if (!_windowActivator(activator)) {
        assert(false, 'Unsafe window shortcut for ${command.id}');
        continue;
      }
      bindings[activator] = _CommandIntent(command);
    }
    _bindings = bindings;
    _commands = effective;
    return _CommandScope(
      root: widget._root,
      focusScope: focusScope,
      commands: effective,
      child: Actions(
        actions: {_CommandIntent: _CommandAction(effective)},
        child: Shortcuts(shortcuts: bindings, child: widget.child),
      ),
    );
  }
}

bool _isCommandPeriod(ShortcutActivator activator) {
  if (activator is CharacterActivator) {
    return activator.character == '.' &&
        activator.meta &&
        !activator.control &&
        !activator.alt;
  }
  final chord = _chord(activator);
  return chord != null &&
      chord.meta &&
      !chord.control &&
      !chord.alt &&
      !chord.shift &&
      chord.keys.length == 1 &&
      chord.keys.single == LogicalKeyboardKey.period;
}
