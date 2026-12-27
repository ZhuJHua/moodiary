import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

bool _isApple(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

abstract final class MKeys {
  static SingleActivator primary(
    LogicalKeyboardKey key, {
    bool shift = false,
    bool alt = false,
    TargetPlatform? platform,
  }) {
    final apple = _isApple(platform ?? defaultTargetPlatform);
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

  /// The key labelled Delete on [platform]'s keyboards.
  static SingleActivator delete({TargetPlatform? platform}) => SingleActivator(
    _isApple(platform ?? defaultTargetPlatform)
        ? LogicalKeyboardKey.backspace
        : LogicalKeyboardKey.delete,
  );

  static String label(ShortcutActivator activator, {TargetPlatform? platform}) {
    final apple = _isApple(platform ?? defaultTargetPlatform);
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
        for (final key in keys) _keyLabel(key, apple: apple),
    ].join(apple ? '' : '+');
  }
}

String _keyLabel(LogicalKeyboardKey key, {required bool apple}) {
  if (!apple) return key.keyLabel;
  if (key == LogicalKeyboardKey.backspace) return '⌫';
  if (key == LogicalKeyboardKey.delete) return '⌦';
  if (key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter) {
    return '↩';
  }
  if (key == LogicalKeyboardKey.escape) return '⎋';
  if (key == LogicalKeyboardKey.tab) return '⇥';
  if (key == LogicalKeyboardKey.arrowUp) return '↑';
  if (key == LogicalKeyboardKey.arrowDown) return '↓';
  if (key == LogicalKeyboardKey.arrowLeft) return '←';
  if (key == LogicalKeyboardKey.arrowRight) return '→';
  return key.keyLabel;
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
