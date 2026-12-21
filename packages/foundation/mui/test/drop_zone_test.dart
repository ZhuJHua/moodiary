import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'editor overlay keeps its inset and passes pointer events through',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: Stack(
            fit: StackFit.expand,
            children: [
              MInkWell(onTap: () => taps++, child: const Text('editor')),
              const MDropZone.overlay(
                active: true,
                wholeWindow: false,
                child: Text('drop'),
              ),
            ],
          ),
        ),
      );
      final frame = find.descendant(
        of: find.byType(MDropZone),
        matching: find.byType(CustomPaint),
      );
      expect(tester.getRect(frame.first), const Rect.fromLTRB(16, 8, 784, 584));
      await tester.tapAt(const Offset(400, 300));
      expect(taps, 1);
    },
  );

  testWidgets('inline drop zone opens the picker by mouse and keyboard', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var picks = 0;
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: Center(
          child: MDropZone(
            active: false,
            onPick: () => picks++,
            focusNode: focus,
            child: const Text('choose'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('choose'));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(picks, 2);
  });

  testWidgets('window feedback appears only during an active drag', (
    tester,
  ) async {
    for (final active in [false, true, false]) {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: Stack(
            children: [
              const SizedBox.expand(),
              Positioned.fill(
                child: MDropZone.overlay(
                  active: active,
                  child: const Text('drop'),
                ),
              ),
            ],
          ),
        ),
      );
      expect(find.text('drop'), active ? findsOneWidget : findsNothing);
      if (active) {
        expect(tester.getCenter(find.text('drop')), const Offset(400, 300));
      }
    }
  });
}
