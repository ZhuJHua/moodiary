import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

abstract final class MKeys {
  static SingleActivator primary(
    LogicalKeyboardKey key, {
    bool shift = false,
    bool alt = false,
    TargetPlatform? platform,
  }) {
    final apple = (platform ?? defaultTargetPlatform).isApple;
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

  static String label(ShortcutActivator activator, {TargetPlatform? platform}) {
    final apple = (platform ?? defaultTargetPlatform).isApple;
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
