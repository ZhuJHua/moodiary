import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _pump(WidgetTester tester, {bool scoped = true}) =>
    tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        builder: (context, child) =>
            scoped ? MInputScope(child: child!) : child!,
        home: MShortcuts(
          commands: [
            MCommand(
              id: 'search',
              label: 'Search',
              activator: MKeys.primary(LogicalKeyboardKey.keyK),
              onInvoke: () {},
            ),
          ],
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MTooltip(
                  message: 'Search',
                  commandId: 'search',
                  child: Text('A'),
                ),
                MTooltip(
                  message: 'Next',
                  shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
                  child: const Text('B'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a named control can omit its duplicate tooltip semantics', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        home: MTooltip(
          message: 'Search',
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label: 'Search',
            child: const SizedBox.square(dimension: 44),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Search'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Search'))
          .getSemanticsData()
          .tooltip,
      isEmpty,
    );
    await tester.longPress(find.byType(MTooltip));
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsOneWidget);
    expect(find.semantics.byLabel('Search'), findsOneWidget);
  });
  testWidgets('Tab shows the focused icon tooltip and leaves in one step', (
    tester,
  ) async {
    final next = FocusNode();
    addTearDown(next.dispose);
    await tester.pumpWidget(
      MuiTestApp(
        home: MInputScope(
          child: MScaffold(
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
      ),
    );
    final iconInk = find.descendant(
      of: find.byType(MIconButton),
      matching: find.byType(MInkWell),
    );
    final originalState = tester.state(iconInk);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(next.hasPrimaryFocus, isTrue);
    expect(find.text('Search', findRichText: true), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsNothing);
    expect(tester.state(iconInk), same(originalState));
  });

  for (final height in [24.0, 96.0]) {
    testWidgets(
      'tooltip stays inside an offset nested overlay with a $height target',
      (tester) async {
        const bounds = ValueKey('nested overlay');
        const target = ValueKey('target');
        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: SizedBox(
                key: bounds,
                width: 180,
                height: 100,
                child: Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (_) => Align(
                        alignment: Alignment.bottomRight,
                        child: MTooltip(
                          message: 'Local hint',
                          child: SizedBox(
                            key: target,
                            width: 44,
                            height: height,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.longPress(find.byKey(target));
        await tester.pumpAndSettle();
        final overlay = tester.getRect(find.byKey(bounds));
        final hint = tester.getRect(
          find
              .ancestor(
                of: find.text('Local hint'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(hint.top, greaterThanOrEqualTo(overlay.top));
        expect(hint.bottom, lessThanOrEqualTo(overlay.bottom));
        expect(hint.left, greaterThanOrEqualTo(overlay.left));
        expect(hint.right, lessThanOrEqualTo(overlay.right));
        if (height == 24) {
          expect(
            hint.bottom,
            lessThan(tester.getTopLeft(find.byKey(target)).dy),
          );
        }
      },
    );
  }
  for (final (gap, sameTooltip) in [(599, false), (601, false), (599, true)]) {
    testWidgets(
      'first hover waits 500ms, next hover after ${gap}ms (same tooltip: $sameTooltip)',
      (tester) async {
        await _pump(tester);
        final keys = defaultTargetPlatform == TargetPlatform.macOS
            ? '⌘K'
            : 'Ctrl+K';
        final first = find.text('Search  $keys');
        final second = find.text('Next  $keys');
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        await mouse.moveTo(const Offset(10, 10));
        await tester.pump();
        await mouse.moveTo(tester.getCenter(find.text('A')));
        await tester.pump(const Duration(milliseconds: 499));
        expect(first, findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(first, findsOneWidget);
        await tester.pumpAndSettle();
        final theme = tester.element(first).theme;
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration ==
                    BoxDecoration(
                      color: theme.colors.inverseSurface,
                      borderRadius: BorderRadius.circular(
                        MuiRadius.forHeight(28),
                      ),
                      boxShadow: theme.elevations.high,
                    ),
          ),
          findsOneWidget,
        );
        await mouse.moveTo(const Offset(10, 10));
        for (
          var frames = 0;
          frames < 60 && first.evaluate().isNotEmpty;
          frames++
        ) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(first, findsNothing);
        await tester.pump(Duration(milliseconds: gap));
        final target = sameTooltip ? first : second;
        await mouse.moveTo(
          tester.getCenter(find.text(sameTooltip ? 'A' : 'B')),
        );
        await tester.pump();
        if (gap > 600 || sameTooltip) {
          expect(target, findsNothing);
          await tester.pump(const Duration(milliseconds: 499));
          expect(target, findsNothing);
          await tester.pump(const Duration(milliseconds: 1));
        }
        expect(target, findsOneWidget);
        await mouse.removePointer();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );
  }

  testWidgets('touch long press shows only the message', (tester) async {
    await _pump(tester);
    expect(
      find.descendant(
        of: find.byType(MTooltip),
        matching: find.byType(FocusableActionDetector),
      ),
      findsNothing,
    );
    await tester.longPress(find.text('A'));
    await tester.pumpAndSettle();
    final message = find.text('Search', findRichText: true);
    expect(message, findsOneWidget);
    expect(find.textContaining('Ctrl+K', findRichText: true), findsNothing);
  });

  testWidgets(
    'no input scope uses the touch tooltip even with pointer density',
    (tester) async {
      await _pump(tester, scoped: false);
      await tester.longPress(find.text('A'));
      await tester.pumpAndSettle();
      expect(find.text('Search', findRichText: true), findsOneWidget);
      expect(find.textContaining('Ctrl+K', findRichText: true), findsNothing);
    },
  );
}
