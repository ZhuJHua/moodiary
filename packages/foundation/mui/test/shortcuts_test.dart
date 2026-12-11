import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

void main() {
  final platforms = TargetPlatformVariant.all();
  testWidgets('primary modifier and platform label', (tester) async {
    final activator = MKeys.primary(LogicalKeyboardKey.keyN, shift: true);
    final apple = [
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    ].contains(defaultTargetPlatform);
    expect(activator.meta, apple);
    expect(activator.control, !apple);
    expect(MKeys.label(activator), apple ? '⌘⇧N' : 'Ctrl+Shift+N');
    expect(() => MKeys.plain(LogicalKeyboardKey.keyN), throwsAssertionError);
  }, variant: platforms);

  test('MKeys.primary honors explicit platform override', () {
    for (final platform in TargetPlatform.values) {
      final apple =
          platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
      final activator = MKeys.primary(
        LogicalKeyboardKey.keyK,
        alt: true,
        platform: platform,
      );
      expect(activator.meta, apple, reason: '$platform');
      expect(activator.control, !apple, reason: '$platform');
      expect(activator.alt, isTrue, reason: '$platform');
      expect(
        MKeys.label(activator, platform: platform),
        apple ? '⌥⌘K' : 'Ctrl+Alt+K',
      );
    }
  });

  test('MKeys.label maps macOS special key glyphs', () {
    const cases = [
      (LogicalKeyboardKey.enter, '↩', 'Enter'),
      (LogicalKeyboardKey.numpadEnter, '↩', 'Numpad Enter'),
      (LogicalKeyboardKey.escape, '⎋', 'Escape'),
      (LogicalKeyboardKey.tab, '⇥', 'Tab'),
      (LogicalKeyboardKey.backspace, '⌫', 'Backspace'),
      (LogicalKeyboardKey.delete, '⌦', 'Delete'),
      (LogicalKeyboardKey.arrowUp, '↑', 'Arrow Up'),
      (LogicalKeyboardKey.arrowDown, '↓', 'Arrow Down'),
      (LogicalKeyboardKey.arrowLeft, '←', 'Arrow Left'),
      (LogicalKeyboardKey.arrowRight, '→', 'Arrow Right'),
    ];
    for (final (key, macLabel, winLabel) in cases) {
      final activator = SingleActivator(key);
      expect(
        MKeys.label(activator, platform: TargetPlatform.macOS),
        macLabel,
        reason: key.debugName,
      );
      expect(
        MKeys.label(activator, platform: TargetPlatform.windows),
        winLabel,
        reason: key.debugName,
      );
    }
  });
}
