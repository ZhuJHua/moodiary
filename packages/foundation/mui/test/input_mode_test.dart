import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'padded hits stay available to touch and yield mouse clicks to the sibling behind',
    (tester) async {
      var expanded = 0;
      var behind = 0;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await tester.pumpWidget(const SizedBox.expand());
      final point =
          tester.getCenter(find.byType(SizedBox)) - const Offset(16, 16);
      await mouse.addPointer(location: point);
      await tester.pumpWidget(
        MInputScope(
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => behind++,
                ),
              ),
              Center(
                child: MHitTarget(
                  onTap: () => expanded++,
                  tapPadding: const EdgeInsets.all(12),
                  child: const SizedBox(width: 24, height: 24),
                ),
              ),
            ],
          ),
        ),
      );
      expect(
        point,
        tester.getTopLeft(find.byType(MHitTarget)) - const Offset(4, 4),
      );
      await mouse.down(point);
      await mouse.up();
      expect(expanded, 0);
      expect(behind, 1);
      await tester.tapAt(point);
      expect(expanded, 1);
      expect(behind, 1);
      await mouse.down(point);
      await mouse.up();
      expect(expanded, 1);
      expect(behind, 2);
      await mouse.removePointer();
    },
  );
  testWidgets(
    'navigation remains available to Shortcuts and pointer down clears focus-visible',
    (tester) async {
      var shortcuts = 0;
      late MuiInputMode kind;
      late bool visible;
      await tester.pumpWidget(
        MuiTestApp(
          home: MInputScope(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.tab): () =>
                    shortcuts++,
              },
              child: Focus(
                autofocus: true,
                child: Builder(
                  builder: (context) {
                    kind = MInputScope.pointerKindOf(context);
                    visible = MInputScope.focusVisibleOf(context);
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final mouse = await tester.startGesture(
        const Offset(10, 10),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(kind, MuiInputMode.pointer);
      await mouse.up();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(visible, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(shortcuts, 1);
      expect(visible, isTrue);
      await tester.tapAt(const Offset(30, 30));
      await tester.pump();
      expect(kind, MuiInputMode.touch);
      expect(visible, isFalse);
    },
  );
}
