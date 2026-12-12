import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/overlays/menu_panel.dart';
import 'package:mui/src/components/overlays/popover.dart' show showPopoverRoute;
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'prefers below with 6px gap even past vertical midpoint when child fits',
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
      // Anchor bottom is 380; bottomLimit is 600 - 12 = 588; belowSpace = 208.
      // 202 + 6 == 208 fits exactly below even though aboveSpace (328) > belowSpace.
      final closed = MPopover.show<void>(
        anchor,
        anchor: .widget(anchor),
        builder: (_) => const SizedBox(width: 120, height: 202),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(MPopover));
      expect(rect.top, 386);
      expect(rect.bottom, 588);

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    },
  );

  testWidgets(
    'flips above when below does not fit with 6px gap and above has more space',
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
      // belowSpace = 208, child height 203 + 6 = 209 > 208 -> flips above.
      final closed = MPopover.show<void>(
        anchor,
        anchor: .widget(anchor),
        builder: (_) => const SizedBox(width: 120, height: 203),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(MPopover));
      expect(rect.bottom, 334);
      expect(rect.top, 131);

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    },
  );

  testWidgets('clamps safely within screen bounds when neither side fits', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 400);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MuiTestApp(
        home: Stack(
          children: [
            Positioned(
              left: 40,
              top: 200,
              width: 80,
              height: 40,
              child: Text('Anchor'),
            ),
          ],
        ),
      ),
    );
    final anchor = tester.element(find.text('Anchor'));
    // aboveSpace = 188, belowSpace = 148; child 300 fits neither side.
    final closed = MPopover.show<void>(
      anchor,
      anchor: .widget(anchor),
      builder: (_) => const SizedBox(width: 120, height: 300),
    );
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byType(MPopover));
    expect(rect.top, 12);
    expect(rect.bottom, 312);

    Navigator.pop(anchor);
    await tester.pumpAndSettle();
    await closed;
  });

  group('scale transform alignment follows resolved placement', () {
    const linear = AnimationStyle(
      duration: Duration(milliseconds: 200),
      curve: Curves.linear,
    );

    testWidgets('scales from anchor center on top edge when placed below', (
      tester,
    ) async {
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
      final closed = MPopover.show<void>(
        anchor,
        anchor: .widget(anchor),
        animationStyle: linear,
        builder: (_) => const SizedBox(width: 120, height: 100),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = tester.getRect(find.byType(MPopover));

      await tester.pumpAndSettle();
      final settled = tester.getRect(find.byType(MPopover));

      // Anchor center x = 80, popover width = 120 starting at x = 40 -> relX = 1/3.
      // At mid (scale = 0.95), left = 80 - 40*0.95 = 42, right = 80 + 80*0.95 = 156.
      expect(mid.top, closeTo(settled.top, 0.01));
      expect(mid.bottom, lessThan(settled.bottom));
      expect(mid.left, closeTo(42.0, 0.1));
      expect(mid.right, closeTo(156.0, 0.1));

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    });

    testWidgets('scales from anchor center on bottom edge when flipped above', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 600);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MuiTestApp(
          home: Stack(
            children: [
              Positioned(
                left: 40,
                top: 420,
                width: 80,
                height: 40,
                child: Text('Anchor'),
              ),
            ],
          ),
        ),
      );
      final anchor = tester.element(find.text('Anchor'));
      final closed = MPopover.show<void>(
        anchor,
        anchor: .widget(anchor),
        animationStyle: linear,
        builder: (_) => const SizedBox(width: 120, height: 200),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = tester.getRect(find.byType(MPopover));

      await tester.pumpAndSettle();
      final settled = tester.getRect(find.byType(MPopover));

      expect(mid.bottom, closeTo(settled.bottom, 0.01));
      expect(mid.top, greaterThan(settled.top));
      expect(mid.left, closeTo(42.0, 0.1));
      expect(mid.right, closeTo(156.0, 0.1));

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    });

    testWidgets('alignEnd flushes trailing edge with anchor right edge', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 600);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MuiTestApp(
          home: Stack(
            children: [
              Positioned(
                left: 260,
                top: 100,
                width: 100,
                height: 36,
                child: Text('Trigger'),
              ),
            ],
          ),
        ),
      );
      final anchor = tester.element(find.text('Trigger'));
      const panelKey = Key('aligned-end');
      final closed = showPopoverRoute<void>(
        anchor,
        anchor: .widget(anchor),
        alignEnd: true,
        builder: (_) => const SizedBox(key: panelKey, width: 180, height: 120),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byKey(panelKey));
      expect(rect.right, closeTo(360.0, 0.01));
      expect(rect.left, closeTo(180.0, 0.01));
      expect(rect.top, closeTo(142.0, 0.01));

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    });

    testWidgets('side submenu scales from topLeft when expanding right', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 400);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MuiTestApp(
          home: Stack(
            children: [
              Positioned(
                left: 40,
                top: 100,
                width: 100,
                height: 36,
                child: Text('Row'),
              ),
            ],
          ),
        ),
      );
      final anchor = tester.element(find.text('Row'));
      const panelKey = Key('side-right');
      final closed = showPopoverRoute<void>(
        anchor,
        anchor: .widget(anchor),
        side: true,
        animationStyle: linear,
        builder: (_) => const SizedBox(key: panelKey, width: 160, height: 120),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = tester.getRect(find.byKey(panelKey));

      await tester.pumpAndSettle();
      final settled = tester.getRect(find.byKey(panelKey));

      expect(settled.left, 140);
      expect(mid.left, closeTo(settled.left, 0.01));
      expect(mid.top, closeTo(settled.top, 0.01));
      expect(mid.right, lessThan(settled.right));

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    });

    testWidgets('side submenu scales from topRight when expanding left', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 400);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MuiTestApp(
          home: Stack(
            children: [
              Positioned(
                left: 480,
                top: 100,
                width: 100,
                height: 36,
                child: Text('Row'),
              ),
            ],
          ),
        ),
      );
      final anchor = tester.element(find.text('Row'));
      const panelKey = Key('side-left');
      final closed = showPopoverRoute<void>(
        anchor,
        anchor: .widget(anchor),
        side: true,
        animationStyle: linear,
        builder: (_) => const SizedBox(key: panelKey, width: 160, height: 120),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = tester.getRect(find.byKey(panelKey));

      await tester.pumpAndSettle();
      final settled = tester.getRect(find.byKey(panelKey));

      expect(settled.right, 480);
      expect(mid.right, closeTo(settled.right, 0.01));
      expect(mid.top, closeTo(settled.top, 0.01));
      expect(mid.left, greaterThan(settled.left));

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    });
  });

  testWidgets('removing trigger widget keeps open popover alive until Escape', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);

    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      MuiTestApp(
        home: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 40, right: 20),
            child: ValueListenableBuilder(
              valueListenable: visible,
              builder: (_, show, _) => show
                  ? const SizedBox(width: 80, height: 32, child: Text('Trig'))
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );

    final anchor = tester.element(find.text('Trig'));
    final closed = MPopover.show<void>(
      anchor,
      anchor: .widget(anchor),
      builder: (_) => const SizedBox(width: 160, height: 80),
    );
    await tester.pumpAndSettle();

    final initialTrigger = tester.getRect(find.text('Trig'));
    final initialPopover = tester.getRect(find.byType(MPopover));
    expect(initialPopover.right, closeTo(initialTrigger.right, 0.01));
    expect(initialPopover.top, closeTo(initialTrigger.bottom + 6, 0.01));

    // Remove trigger: popover retains its anchor rect and stays open until Escape.
    visible.value = false;
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(MPopover)), initialPopover);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MPopover), findsNothing);
    await closed;
  });

  testWidgets('window size change closes an open popover cleanly', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MuiTestApp(
        home: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: EdgeInsets.only(top: 40, right: 20),
            child: SizedBox(width: 80, height: 32, child: Text('Trig')),
          ),
        ),
      ),
    );

    final anchor = tester.element(find.text('Trig'));
    var resolved = false;
    final closed = MPopover.show<void>(
      anchor,
      anchor: .widget(anchor),
      builder: (_) => const SizedBox(width: 160, height: 80),
    ).whenComplete(() => resolved = true);
    await tester.pumpAndSettle();
    expect(find.byType(MPopover), findsOneWidget);

    tester.view.physicalSize = const Size(1100, 600);
    await tester.pumpAndSettle();

    expect(find.byType(MPopover), findsNothing);
    expect(resolved, isTrue);
    expect(find.text('Trig'), findsOneWidget);
    await closed;
  });

  testWidgets(
    'window size change closes open submenu and parent menu without popping unrelated routes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: Center(child: Text('Home')),
        ),
      );

      final navigator = Navigator.of(tester.element(find.text('Home')));
      navigator.push<void>(
        MPageRoute(
          builder: (_) => Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 40),
              child: MMenuButton<int>(
                entries: const [
                  MMenuEntry(value: 1, label: 'First'),
                  MMenuEntry(
                    value: 2,
                    label: 'More',
                    submenu: [MMenuEntry(value: 3, label: 'Child')],
                  ),
                ],
                onSelected: (_) {},
                child: const SizedBox(
                  width: 80,
                  height: 32,
                  child: Text('Detail Menu'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Detail Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuPanel), findsNWidgets(2));
      expect(find.text('Child'), findsOneWidget);

      tester.view.physicalSize = const Size(1200, 600);
      await tester.pumpAndSettle();

      expect(find.byType(MenuPanel), findsNothing);
      expect(find.text('First'), findsNothing);
      expect(find.text('Child'), findsNothing);
      expect(find.text('Detail Menu'), findsOneWidget);
      expect(navigator.canPop(), isTrue);
    },
  );

  testWidgets(
    'soft keyboard viewInsets change keeps touch-anchored popover open above IME',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.touch(),
          home: Stack(
            children: [
              Positioned(
                left: 24,
                top: 420,
                width: 80,
                height: 40,
                child: Text('Anchor'),
              ),
            ],
          ),
        ),
      );
      final anchor = tester.element(find.text('Anchor'));
      const panelKey = Key('touch-ime');
      final closed = showPopoverRoute<void>(
        anchor,
        anchor: .widget(anchor),
        touchMenuAnchor: true,
        builder: (_) => const SizedBox(key: panelKey, width: 168, height: 120),
      );
      await tester.pumpAndSettle();
      // Without keyboard, fits below: y = 460 + 6 = 466.
      expect(tester.getRect(find.byKey(panelKey)).top, 466);

      // Keyboard opens (bottom inset 350 -> bottomLimit = 800 - 12 - 350 = 438).
      tester.view.viewInsets = const FakeViewPadding(bottom: 350);
      await tester.pumpAndSettle();
      expect(find.byKey(panelKey), findsOneWidget);
      final afterIme = tester.getRect(find.byKey(panelKey));
      expect(afterIme.bottom, lessThanOrEqualTo(438));
      expect(afterIme.bottom, 414);

      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await closed;
    },
  );

  testWidgets('popover follows separate entry and exit durations', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(
        density: MuiDensity.pointer(),
        platform: TargetPlatform.macOS,
        home: MScaffold(body: Text('Anchor')),
      ),
    );
    final anchor = tester.element(find.text('Anchor'));
    final result = MPopover.show<int>(
      anchor,
      anchor: .widget(anchor),
      animationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 50),
        reverseDuration: Duration(milliseconds: 400),
      ),
      builder: (_) => const Text('Panel'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 51));
    final route = ModalRoute.of(tester.element(find.text('Panel')))!;
    expect(route.animation!.isCompleted, isTrue);
    Navigator.of(anchor).pop(7);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(route.animation!.value, closeTo(.5, .01));
    await tester.pumpAndSettle();
    expect(find.text('Panel'), findsNothing);
    expect(await result, 7);
  });

  testWidgets('widget and global rect anchors agree in an offset navigator', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        platform: TargetPlatform.macOS,
        home: MScaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 300,
              child: Navigator(
                onGenerateRoute: (_) => MPageRoute<void>(
                  builder: (_) => const Align(
                    alignment: Alignment(-0.5, -0.5),
                    child: Text('Trigger'),
                  ),
                ),
              ),
            ),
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
  });
}
