import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('placement and clamping', () {
    testWidgets('side popovers flip left at the right edge', (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: Align(alignment: Alignment.centerRight, child: Text('Mood')),
        ),
      );
      final trigger = find.text('Mood');
      final context = tester.element(trigger);
      final closed = MPopover.show<void>(
        context,
        anchor: MOverlayAnchor.widget(context),
        side: true,
        builder: (_) => const Text('Options'),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopRight(find.byType(MPopover)).dx,
        tester.getTopLeft(trigger).dx,
      );
      Navigator.pop(tester.element(find.text('Options')));
      await tester.pumpAndSettle();
      await closed;
    });
    testWidgets(
      'opens anchored below trigger for widget and global rect anchors',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            density: MuiDensity.pointer(),
            home: MScaffold(
              body: Align(
                alignment: Alignment(-0.5, -0.5),
                child: Text('Trigger'),
              ),
            ),
          ),
        );
        final trigger = find.text('Trigger');
        final context = tester.element(trigger);
        final rect = tester.getRect(trigger);

        for (final anchor in [
          MOverlayAnchor.widget(context),
          MOverlayAnchor.rect(rect),
        ]) {
          final closed = MPopover.show<void>(
            context,
            anchor: anchor,
            builder: (_) => const Text('Panel'),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(find.byType(MPopover)),
            rect.bottomLeft + const Offset(0, 6),
          );
          Navigator.pop(tester.element(find.text('Panel')));
          await tester.pumpAndSettle();
          await closed;
        }
      },
    );

    testWidgets(
      'flips above when below does not fit and clamps inside viewport',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 600);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          const MuiTestApp(
            home: Stack(
              children: [
                Positioned(
                  left: 40,
                  top: 340,
                  width: 80,
                  height: 40,
                  child: Text('Anchor'),
                ),
              ],
            ),
          ),
        );
        final anchor = tester.element(find.text('Anchor'));

        // Does not fit below (belowSpace = 208, child 203 + 6) -> flips above.
        final above = MPopover.show<void>(
          anchor,
          anchor: .widget(anchor),
          builder: (_) => const SizedBox(width: 120, height: 203),
        );
        await tester.pumpAndSettle();
        final aboveRect = tester.getRect(find.byType(MPopover));
        expect(aboveRect.bottom, 334);
        expect(aboveRect.top, 131);
        Navigator.pop(anchor);
        await tester.pumpAndSettle();
        await above;

        // Fits neither side -> clamps within screen padding.
        tester.view.physicalSize = const Size(400, 400);
        await tester.pumpAndSettle();
        final clamped = MPopover.show<void>(
          anchor,
          anchor: .widget(anchor),
          builder: (_) => const SizedBox(width: 120, height: 300),
        );
        await tester.pumpAndSettle();
        final clampedRect = tester.getRect(find.byType(MPopover));
        expect(clampedRect.top, greaterThanOrEqualTo(12));
        expect(clampedRect.bottom, lessThanOrEqualTo(388));
        Navigator.pop(anchor);
        await tester.pumpAndSettle();
        await clamped;
      },
    );
  });

  group('dismissal and focus', () {
    testWidgets(
      'dismisses on outside tap, Escape, or window resize and returns pop value',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          const MuiTestApp(home: Center(child: Text('Anchor'))),
        );
        final anchor = tester.element(find.text('Anchor'));

        final outsideTap = MPopover.show<int>(
          anchor,
          anchor: .widget(anchor),
          builder: (_) => const SizedBox(width: 140, height: 80),
        );
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(await outsideTap, isNull);

        final escape = MPopover.show<int>(
          anchor,
          anchor: .widget(anchor),
          builder: (_) => const SizedBox(width: 140, height: 80),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await escape, isNull);

        final resized = MPopover.show<int>(
          anchor,
          anchor: .widget(anchor),
          builder: (_) => const SizedBox(width: 140, height: 80),
        );
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(1100, 600);
        await tester.pumpAndSettle();
        expect(await resized, isNull);
        expect(find.byType(MPopover), findsNothing);

        final result = MPopover.show<int>(
          anchor,
          anchor: .widget(anchor),
          builder: (context) => MButton(
            label: 'Pick',
            onPressed: () => Navigator.pop(context, 7),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        expect(await result, 7);
      },
    );

    testWidgets(
      'traps keyboard focus and returns focus to trigger on dismiss',
      (tester) async {
        final trigger = FocusNode();
        final first = FocusNode();
        final second = FocusNode();
        addTearDown(() {
          trigger.dispose();
          first.dispose();
          second.dispose();
        });

        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: Center(
                child: Builder(
                  builder: (context) => MInkWell(
                    autofocus: true,
                    focusNode: trigger,
                    onTap: () => MPopover.show<void>(
                      context,
                      anchor: .widget(context),
                      builder: (_) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Focus(
                            autofocus: true,
                            focusNode: first,
                            child: const Text('First'),
                          ),
                          Focus(focusNode: second, child: const Text('Second')),
                        ],
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(first.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(second.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(first.hasPrimaryFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(trigger.hasPrimaryFocus, isTrue);
      },
    );
  });
}
