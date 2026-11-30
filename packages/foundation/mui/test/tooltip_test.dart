import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

const _decoration = BoxDecoration(
  color: Color(0xff314257),
  borderRadius: BorderRadius.all(Radius.circular(11)),
);

Future<void> _pump(WidgetTester tester, {bool scoped = true}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: buildMuiTheme(
          brightness: Brightness.light,
          density: const MuiDensity.pointer(),
        ),
        builder: (context, child) => TooltipTheme(
          data: const TooltipThemeData(decoration: _decoration),
          child: scoped ? MInputScope(child: child!) : child!,
        ),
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
  testWidgets('Tab shows the focused icon tooltip and leaves in one step', (
    tester,
  ) async {
    final next = FocusNode();
    addTearDown(next.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMuiTheme(brightness: Brightness.light),
        home: MInputScope(
          child: Scaffold(
            body: Row(
              children: [
                MTooltip(
                  message: 'Search',
                  child: IconButton(
                    onPressed: () {},
                    icon: const Icon(LucideIcons.search),
                  ),
                ),
                TextButton(
                  focusNode: next,
                  onPressed: () {},
                  child: const Text('Next'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(700, 500));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(next.hasPrimaryFocus, isTrue);
    expect(find.text('Search', findRichText: true), findsNothing);
    await mouse.removePointer();
  });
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
        final tooltip = tester.widget<Tooltip>(find.byType(Tooltip).first);
        expect(tooltip.richMessage!.toPlainText(), 'Search  $keys');
        final theme = tester.element(find.byType(Tooltip).first).theme;
        expect(
          tooltip.decoration,
          _decoration.copyWith(boxShadow: theme.elevations.high),
        );
        expect(tooltip.positionDelegate, isNull);
        await mouse.moveTo(tester.getCenter(find.text('A')));
        await tester.pump(const Duration(milliseconds: 499));
        expect(first, findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(first, findsOneWidget);
        await tester.pumpAndSettle();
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

  testWidgets('touch inherits TooltipTheme and only shows the message', (
    tester,
  ) async {
    await _pump(tester);
    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip).first);
    expect(tooltip.message, 'Search');
    expect(tooltip.richMessage, isNull);
    expect(tooltip.decoration, isNull);
    expect(tooltip.waitDuration, isNull);
    expect(
      find.descendant(
        of: find.byType(MTooltip),
        matching: find.byType(FocusableActionDetector),
      ),
      findsNothing,
    );
    await tester.longPress(find.text('A'));
    await tester.pumpAndSettle();
    expect(find.text('Search', findRichText: true), findsOneWidget);
    expect(find.textContaining('Ctrl+K', findRichText: true), findsNothing);
  });

  testWidgets(
    'no input scope uses the touch tooltip even with pointer density',
    (tester) async {
      await _pump(tester, scoped: false);
      final tooltip = tester.widget<Tooltip>(find.byType(Tooltip).first);
      expect(tooltip.message, 'Search');
      expect(tooltip.richMessage, isNull);
      expect(tooltip.waitDuration, isNull);
    },
  );
}
