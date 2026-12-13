import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

import 'support/ink_paint.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);
const _box = SizedBox(width: 100, height: 40);

Widget _host(Widget child, {bool? disableAnimations}) => MuiTestApp(
  theme: _mui,
  disableAnimations: disableAnimations,
  home: MScaffold(body: Center(child: child)),
);

double _level(WidgetTester tester, Finder ink) => inkColor(tester, ink).a;

bool _pressed(WidgetTester tester, Finder ink) =>
    paintedColor(_mui.colors.fillHover).matches(inkColor(tester, ink), {});

void main() {
  group('pointer, hover, and disabled states', () {
    testWidgets(
      'press holds briefly, fades out, and respects reduced motion and fade variant',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          _host(MInkWell(onTap: () => taps++, child: _box)),
        );
        final ink = find.byType(MInkWell);
        final g = await tester.startGesture(tester.getCenter(ink));
        await tester.pump();
        expect(_pressed(tester, ink), isTrue);
        await g.up();
        await tester.pump(const Duration(milliseconds: 90));
        expect((_pressed(tester, ink), taps), (true, 1));
        await tester.pumpAndSettle();
        expect(_level(tester, ink), 0);

        // Reduced motion releases immediately.
        await tester.pumpWidget(
          _host(MInkWell(onTap: () {}, child: _box), disableAnimations: true),
        );
        final g2 = await tester.startGesture(tester.getCenter(ink));
        await tester.pump(const Duration(milliseconds: 300));
        await g2.up();
        await tester.pump();
        expect(_level(tester, ink), 0);

        // Fade variant dims content opacity instead of painting an overlay.
        await tester.pumpWidget(
          _host(MInkWell.fade(onTap: () {}, child: _box)),
        );
        double opacity() => tester
            .widget<FadeTransition>(
              find.descendant(of: ink, matching: find.byType(FadeTransition)),
            )
            .opacity
            .value;
        final g3 = await tester.startGesture(tester.getCenter(ink));
        await tester.pump();
        expect(
          (_level(tester, ink), opacity()),
          (0, _mui.states.pressedContentOpacity),
        );
        await g3.up();
        await tester.pumpAndSettle();
        expect(opacity(), 1);
      },
    );

    testWidgets(
      'mouse hover updates overlay and cursor, and clears when disabled',
      (tester) async {
        Future<void> mount(bool enabled) => tester.pumpWidget(
          _host(MInkWell(enabled: enabled, onTap: () {}, child: _box)),
        );
        MouseCursor? cursor() =>
            RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
        await mount(true);
        final ink = find.byType(MInkWell);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(ink));
        await tester.pumpAndSettle();
        expect(inkColor(tester, ink), paintedColor(_mui.colors.fill));
        expect(cursor(), SystemMouseCursors.click);

        await mouse.down(tester.getCenter(ink));
        await tester.pump(const Duration(milliseconds: 150));
        expect(_pressed(tester, ink), isTrue);
        await mouse.up();
        await tester.pumpAndSettle();
        expect(inkColor(tester, ink), paintedColor(_mui.colors.fill));

        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect(_level(tester, ink), 0);

        await mount(false);
        await mouse.moveTo(tester.getCenter(ink));
        await tester.pumpAndSettle();
        expect((_level(tester, ink), cursor()), (0, SystemMouseCursors.basic));
      },
    );

    testWidgets(
      'disabling while held cancels tap and callback-free ink passes hits through',
      (tester) async {
        var taps = 0;
        Future<void> mount(bool enabled) => tester.pumpWidget(
          _host(MInkWell(enabled: enabled, onTap: () => taps++, child: _box)),
        );
        await mount(true);
        final ink = find.byType(MInkWell);
        final held = await tester.startGesture(tester.getCenter(ink));
        await tester.pump(const Duration(milliseconds: 150));
        await mount(false);
        expect(_level(tester, ink), 0);
        await held.up();
        await tester.pumpAndSettle();
        expect(taps, 0);

        var behind = 0;
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 100,
              height: 40,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => behind++,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const Positioned.fill(child: MInkWell(child: SizedBox())),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.byType(MInkWell), warnIfMissed: false);
        expect(behind, 1);
      },
    );

    testWidgets(
      'secondary click and macOS control-click report global coordinates',
      (tester) async {
        Offset? position;
        var taps = 0;
        await tester.pumpWidget(
          MuiTestApp(
            theme: _mui,
            platform: TargetPlatform.macOS,
            home: Center(
              child: MInkWell(
                onTap: () => taps++,
                onSecondaryTapAt: (v) => position = v,
                child: _box,
              ),
            ),
          ),
        );
        final point =
            tester.getCenter(find.byType(MInkWell)) + const Offset(4, 2);
        final right = await tester.startGesture(
          point,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await right.up();
        expect((position, taps), (point, 0));

        position = null;
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        final ctrl = await tester.startGesture(
          point,
          kind: PointerDeviceKind.mouse,
        );
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await ctrl.up();
        expect((position, taps), (point, 0));
        await tester.pumpAndSettle();
      },
    );
  });

  group('keyboard focus and indicators', () {
    testWidgets(
      'Tab shows external ring, Enter/Space activate once, modified shortcuts pass through',
      (tester) async {
        final node = FocusNode();
        final empty = FocusNode();
        addTearDown(node.dispose);
        addTearDown(empty.dispose);
        var taps = 0;
        var shortcuts = 0;
        await tester.pumpWidget(
          _host(
            CallbackShortcuts(
              bindings: {
                const SingleActivator(
                  LogicalKeyboardKey.enter,
                  control: true,
                ): () =>
                    shortcuts++,
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MInkWell(focusNode: empty, child: const SizedBox(height: 20)),
                  ClipRRect(
                    child: MInkWell(
                      onTap: () => taps++,
                      focusNode: node,
                      child: _box,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        final ring = find.byType(CompositedTransformFollower);
        await tester.tap(
          find.byType(MInkWell).last,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(node.hasPrimaryFocus, isTrue);
        expect(ring, findsNothing);

        node.unfocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(empty.canRequestFocus, isFalse);
        expect(node.hasPrimaryFocus, isTrue);
        expect(ring, findsOneWidget);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        expect(taps, 3);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        expect(shortcuts, 1);
      },
    );

    testWidgets(
      'supports inset/none indicators and clips scrolling focus ring',
      (tester) async {
        Future<void> mount(MFocusIndicator ind) => tester.pumpWidget(
          _host(MInkWell(onTap: () {}, focusIndicator: ind, child: _box)),
        );
        final insetRing = find.descendant(
          of: find.byType(MInkWell),
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.child == null,
          ),
        );
        await mount(MFocusIndicator.inset);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(
          tester.getRect(insetRing),
          tester.getRect(find.byType(MInkWell)),
        );
        await mount(MFocusIndicator.none);
        await tester.pumpAndSettle();
        expect(insetRing, findsNothing);

        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 120,
              height: 100,
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    MInkWell(onTap: () {}, child: _box),
                    const SizedBox(height: 200),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final clip = find.descendant(
          of: find.byType(CompositedTransformFollower),
          matching: find.byType(ClipRect),
        );
        bool clippedOut() => tester
            .widget<ClipRect>(clip)
            .clipper!
            .getClip(tester.getSize(clip))
            .isEmpty;
        expect(clippedOut(), isFalse);
        scroll.jumpTo(80);
        await tester.pump();
        expect(clippedOut(), isTrue);
      },
    );
  });

  group('nested ink, scroll cancellation, and semantics', () {
    testWidgets(
      'inner ink suppresses outer highlight and scroll cancels active press',
      (tester) async {
        await tester.pumpWidget(
          _host(
            ListView(
              children: [
                MInkWell(
                  key: const ValueKey('outer'),
                  onTap: () {},
                  child: SizedBox(
                    width: 200,
                    height: 80,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: MInkWell(
                        key: const ValueKey('inner'),
                        onTap: () {},
                        child: const SizedBox.square(dimension: 60),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        );
        final outer = find.byKey(const ValueKey('outer'));
        final inner = find.byKey(const ValueKey('inner'));
        final g = await tester.startGesture(tester.getCenter(inner));
        await tester.pump(const Duration(milliseconds: 150));
        expect((_pressed(tester, inner), _level(tester, outer)), (true, 0));

        await g.moveBy(const Offset(0, -60));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(_level(tester, outer), 0);
        await g.up();
        await tester.pumpAndSettle();
        expect(_level(tester, inner), 0);
      },
    );

    testWidgets('respects ExcludeFocus and semanticButton: false', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _host(
            ExcludeFocus(
              child: MInkWell(onTap: () {}, child: const Text('Open')),
            ),
          ),
        );
        expect(
          tester.getSemantics(find.text('Open')),
          isSemantics(
            isFocusable: false,
            hasFocusAction: false,
            hasTapAction: true,
          ),
        );

        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          _host(
            MInkWell(
              semanticButton: false,
              focusNode: node,
              onTap: () {},
              child: const Text('Custom'),
            ),
          ),
        );
        node.requestFocus();
        await tester.pump();
        await tester.pump();
        expect(
          tester.getSemantics(find.text('Custom')),
          isSemantics(
            label: 'Custom',
            isButton: false,
            isFocusable: true,
            isFocused: true,
            hasFocusAction: true,
            hasTapAction: true,
          ),
        );
      } finally {
        semantics.dispose();
      }
    });
  });
}
