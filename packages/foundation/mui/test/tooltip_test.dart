import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MTooltip', () {
    testWidgets(
      'shows after hover delay, hands off quickly to sibling, and hides on exit',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: TargetPlatform.windows,
            home: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MTooltip(
                    message: 'Search',
                    shortcut: MKeys.primary(
                      LogicalKeyboardKey.keyK,
                      platform: TargetPlatform.windows,
                    ),
                    child: const Text('A'),
                  ),
                  MTooltip(
                    message: 'Next',
                    shortcut: MKeys.primary(
                      LogicalKeyboardKey.keyK,
                      platform: TargetPlatform.windows,
                    ),
                    child: const Text('B'),
                  ),
                ],
              ),
            ),
          ),
        );

        final first = find.text('Search  Ctrl+K', findRichText: true);
        final second = find.text('Next  Ctrl+K', findRichText: true);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(10, 10));
        addTearDown(mouse.removePointer);

        await mouse.moveTo(tester.getCenter(find.text('A')));
        await tester.pump(const Duration(milliseconds: 499));
        expect(first, findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(first, findsOneWidget);

        await mouse.moveTo(const Offset(10, 10));
        for (var i = 0; i < 60 && first.evaluate().isNotEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(first, findsNothing);

        // Warm handoff to sibling shows without the initial delay.
        await tester.pump(const Duration(milliseconds: 200));
        await mouse.moveTo(tester.getCenter(find.text('B')));
        await tester.pump();
        expect(second, findsOneWidget);

        await mouse.moveTo(const Offset(10, 10));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(second, findsNothing);
      },
    );

    testWidgets('shows on touch long-press without triggering child tap', (
      tester,
    ) async {
      var presses = 0;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          home: MScaffold(
            body: Center(
              child: MIconButton(
                tooltip: 'Star',
                icon: const Icon(LucideIcons.star),
                onPressed: () => presses++,
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(MIconButton)),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(find.text('Star'), findsOneWidget);
      await gesture.up();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(presses, 0);
    });

    testWidgets(
      'shows on keyboard focus, dismisses on Escape, and hides on blur',
      (tester) async {
        final next = FocusNode();
        addTearDown(next.dispose);
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: Row(
                children: [
                  MTooltip(
                    message: 'Search',
                    child: MIconButton(
                      onPressed: () {},
                      icon: const Icon(LucideIcons.search),
                    ),
                  ),
                  MInkWell(
                    focusNode: next,
                    onTap: () {},
                    child: const Text('Next'),
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.text('Search', findRichText: true), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Search', findRichText: true), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(next.hasPrimaryFocus, isTrue);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(find.text('Search', findRichText: true), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.text('Search', findRichText: true), findsNothing);
      },
    );
  });
}
