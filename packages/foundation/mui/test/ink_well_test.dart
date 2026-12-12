import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);

Widget host(Widget child, {bool? disableAnimations}) => MuiTestApp(
  theme: _mui,
  disableAnimations: disableAnimations,
  home: MScaffold(body: Center(child: child)),
);

Color overlayColorOf(WidgetTester tester, Finder inkWell) {
  final box = tester.widget<ColoredBox>(
    find.descendant(of: inkWell, matching: find.byType(ColoredBox)).last,
  );
  return box.color;
}

double level(WidgetTester tester, Finder inkWell) =>
    overlayColorOf(tester, inkWell).a;

bool isPressed(WidgetTester tester, Finder inkWell) =>
    overlayColorOf(tester, inkWell) ==
    tester.element(inkWell).theme.colors.fillHover;

Future<void> frames(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 16));
}

Widget nested({
  required VoidCallback? outerTap,
  VoidCallback? outerLongPress,
  required Widget inner,
}) => MInkWell(
  key: const ValueKey('outer'),
  onTap: outerTap,
  onLongPress: outerLongPress,
  child: SizedBox(
    width: 200,
    height: 60,
    child: Align(alignment: Alignment.centerRight, child: inner),
  ),
);

class _Probe extends StatefulWidget {
  final void Function() onInit;

  const _Probe({required this.onInit});

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 100, height: 40);
}

void main() {
  testWidgets('list viewport clips a scrolling focus ring and restores it', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 120,
          height: 100,
          child: SingleChildScrollView(
            controller: controller,
            child: Column(
              children: [
                const SizedBox(height: 20),
                MInkWell(
                  onTap: () {},
                  child: const SizedBox(width: 80, height: 40),
                ),
                const SizedBox(height: 200),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final ring = find.byType(CompositedTransformFollower);
    final clip = find.descendant(of: ring, matching: find.byType(ClipRect));
    Rect visible() =>
        tester.widget<ClipRect>(clip).clipper!.getClip(tester.getSize(clip));
    expect(tester.getSize(clip), const Size(88, 48));
    final painter = find.descendant(
      of: clip,
      matching: find.byType(CustomPaint),
    );
    expect(
      painter,
      paints..rsuperellipse(
        color: _mui.colors.focus,
        strokeWidth: 2,
        rsuperellipse: RSuperellipse.fromRectAndRadius(
          const Rect.fromLTWH(1, 1, 86, 46),
          Radius.zero,
        ),
      ),
    );
    expect(visible(), const Rect.fromLTWH(0, 0, 88, 48));
    controller.jumpTo(30);
    await tester.pump();
    expect(visible(), const Rect.fromLTRB(0, 14, 88, 48));
    expect(clip, paints..clipRect(rect: visible()));
    controller.jumpTo(80);
    await tester.pump();
    expect(visible().isEmpty, isTrue);
    expect(clip, paints..clipRect(rect: visible()));
    controller.jumpTo(0);
    await tester.pump();
    expect(visible(), const Rect.fromLTWH(0, 0, 88, 48));
    expect(clip, paints..clipRect(rect: visible()));
  });
  testWidgets(
    'touch drags starting on a foreground button respect its hit behavior',
    (tester) async {
      var drags = 0;
      for (final active in [true, false]) {
        await tester.pumpWidget(
          host(
            Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: (_) => drags++,
                  ),
                ),
                Center(
                  child: MInkWell(
                    onTap: active ? () {} : null,
                    child: const SizedBox.square(dimension: 48),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.dragFrom(
          tester.getCenter(find.byType(MInkWell)),
          const Offset(0, 100),
        );
        expect(drags, active ? 0 : 1);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'filled circle button uses accentHover for mouse hover and accentPressed for touch press',
    (tester) async {
      await tester.pumpWidget(
        host(MCircleButton(icon: const SizedBox(), onPressed: () {})),
      );
      final ink = find.byType(MInkWell);
      final theme = tester.element(ink).theme;
      Color fill() => overlayColorOf(tester, ink);
      expect(fill(), theme.colors.accent);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(ink));
      await tester.pumpAndSettle();
      expect(fill(), theme.colors.accentHover);
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(fill(), theme.colors.accent);
      final touch = await tester.startGesture(tester.getCenter(ink));
      await tester.pumpAndSettle();
      expect(fill(), theme.colors.accentPressed);
      await touch.up();
      await tester.pumpAndSettle();
      expect(fill(), theme.colors.accent);
    },
  );
  testWidgets('macOS control-click invokes only the secondary callback', (
    tester,
  ) async {
    Offset? position;
    var taps = 0;
    var longPresses = 0;
    await tester.pumpWidget(
      MuiTestApp(
        theme: _mui,
        platform: TargetPlatform.macOS,
        home: Center(
          child: MInkWell(
            onTap: () => taps++,
            onLongPress: () => longPresses++,
            onSecondaryTapAt: (value) => position = value,
            child: const SizedBox(width: 100, height: 40),
          ),
        ),
      ),
    );
    final point = tester.getCenter(find.byType(MInkWell));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    final mouse = await tester.startGesture(
      point,
      kind: PointerDeviceKind.mouse,
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(milliseconds: 800));
    await mouse.up();
    expect(longPresses, 0);
    expect(taps, 0);
    expect(position, point);
    await tester.pumpAndSettle();
  });
  for (final pressed in [0.0, 0.1]) {
    testWidgets(
      'mouse press replaces the hover color even with alpha $pressed',
      (tester) async {
        final hoverColor = _mui.colors.fill;
        final pressedColor = _mui.colors.accent.withValues(alpha: pressed);
        await tester.pumpWidget(
          MuiTestApp(
            theme: _mui,
            home: Center(
              child: MInkWell(
                hoverColor: hoverColor,
                pressedColor: pressedColor,
                onTap: () {},
                child: const SizedBox.square(dimension: 48),
              ),
            ),
          ),
        );
        final ink = find.byType(MInkWell);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        final center = tester.getCenter(ink);
        await mouse.addPointer(location: center);
        await tester.pumpAndSettle();
        expect(overlayColorOf(tester, ink), hoverColor);
        await mouse.down(center);
        await tester.pump(const Duration(milliseconds: 150));
        expect(overlayColorOf(tester, ink), pressedColor);
        await mouse.up();
        await tester.pumpAndSettle();
        expect(overlayColorOf(tester, ink), hoverColor);
        await mouse.removePointer();
        await tester.pumpAndSettle();
        expect(level(tester, ink), 0);
      },
    );
  }
  testWidgets('mouse hover animates the overlay and selects the cursor', (
    tester,
  ) async {
    Future<void> mount(bool enabled) => tester.pumpWidget(
      host(
        MInkWell(
          enabled: enabled,
          onTap: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    await mount(true);
    final ink = find.byType(MInkWell);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(ink));
    await tester.pumpAndSettle();
    expect(overlayColorOf(tester, ink), tester.element(ink).theme.colors.fill);
    MouseCursor? cursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
    expect(cursor(), SystemMouseCursors.click);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(level(tester, ink), 0);
    await mount(false);
    await mouse.moveTo(tester.getCenter(ink));
    await tester.pumpAndSettle();
    expect(cursor(), SystemMouseCursors.basic);
    expect(level(tester, ink), 0);
    await mouse.removePointer();
  });

  testWidgets(
    'one keyboard stop activates once and draws outside the parent clip',
    (tester) async {
      final node = FocusNode();
      final empty = FocusNode();
      addTearDown(node.dispose);
      addTearDown(empty.dispose);
      var taps = 0;
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MInkWell(focusNode: empty, child: const SizedBox(height: 20)),
              ClipRRect(
                child: MInkWell(
                  onTap: () => taps++,
                  focusNode: node,
                  child: const SizedBox(width: 80, height: 40),
                ),
              ),
            ],
          ),
        ),
      );
      final ink = find.byType(MInkWell).last;
      final ring = find.byType(CompositedTransformFollower);
      final mouse = await tester.startGesture(
        tester.getCenter(ink),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.up();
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
      final clip = tester.renderObject(find.byType(ClipRRect));
      for (
        RenderObject? ancestor = tester.renderObject(ring);
        ancestor != null;
        ancestor = ancestor.parent
      ) {
        expect(ancestor, isNot(same(clip)));
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      expect(taps, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(taps, 3);
    },
  );

  testWidgets('modified activation repeats reach ancestor shortcuts', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: CallbackShortcuts(
          bindings: {
            const SingleActivator(
              LogicalKeyboardKey.enter,
              control: true,
            ): () =>
                calls++,
          },
          child: MInkWell(
            autofocus: true,
            onTap: () {},
            child: const Text('Button'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(calls, 2);
  });

  testWidgets(
    'secondary tap reports global coordinates and preserves primary action',
    (tester) async {
      Offset? position;
      var taps = 0;
      await tester.pumpWidget(
        host(
          MInkWell(
            onTap: () => taps++,
            onSecondaryTapAt: (value) => position = value,
            child: const SizedBox(width: 80, height: 40),
          ),
        ),
      );
      final point =
          tester.getCenter(find.byType(MInkWell)) + const Offset(5, 6);
      final mouse = await tester.startGesture(
        point,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.up();
      expect(position, point);
      expect(taps, 0);
      await tester.pumpAndSettle();
    },
  );

  testWidgets('the inset ring stays inside the control and none removes it', (
    tester,
  ) async {
    Future<void> mount(MFocusIndicator indicator) => tester.pumpWidget(
      host(
        MInkWell(
          onTap: () {},
          focusIndicator: indicator,
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    final ring = find.descendant(
      of: find.byType(MInkWell),
      matching: find.byType(CustomPaint),
    );
    await mount(MFocusIndicator.inset);
    expect(ring, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(tester.getRect(ring), tester.getRect(find.byType(MInkWell)));
    expect(
      ring,
      paints..something((method, arguments) {
        if (method != #drawRSuperellipse) return false;
        final paint = arguments[1] as Paint;
        final rect = (arguments[0] as RSuperellipse).outerRect;
        return paint.style == PaintingStyle.stroke &&
            rect.inflate(paint.strokeWidth / 2) ==
                Offset.zero & const Size(100, 40);
      }),
    );
    await mount(MFocusIndicator.none);
    await tester.pumpAndSettle();
    expect(ring, findsNothing);
  });

  testWidgets('touch semantics keep the GestureDetector node count', (
    tester,
  ) async {
    const label = Text('Open');
    final semantics = tester.ensureSemantics();
    int count(SemanticsNode node) =>
        1 +
        node
            .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
            .fold<int>(0, (total, child) => total + count(child));
    int nodes() => count(
      tester
          .renderObject(find.byType(MScaffold))
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    await tester.pumpWidget(host(GestureDetector(onTap: () {}, child: label)));
    final before = nodes();
    await tester.pumpWidget(host(MInkWell(onTap: () {}, child: label)));
    expect(nodes(), before);
    semantics.dispose();
  });
  testWidgets('按下出现遮罩，快速点按也至少留 100ms 再淡出', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        MInkWell(
          onTap: () => taps++,
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    final finder = find.byType(MInkWell);
    expect(level(tester, finder), 0);

    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump();
    expect(isPressed(tester, finder), isTrue);

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 90));
    expect(isPressed(tester, finder), isTrue);
    expect(taps, 1);

    await tester.pump(const Duration(milliseconds: 20));
    await frames(tester);
    expect(
      level(tester, finder),
      inExclusiveRange(0, _mui.colors.fillHover.a),
      reason: '要淡出，不是硬切',
    );
    await tester.pumpAndSettle();
    expect(level(tester, finder), 0);
  });

  testWidgets('reduced motion releases pressed feedback immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        MInkWell(onTap: () {}, child: const Text('Press')),
        disableAnimations: true,
      ),
    );
    final ink = find.byType(MInkWell);
    final gesture = await tester.startGesture(tester.getCenter(ink));
    await tester.pump(const Duration(milliseconds: 300));
    expect(isPressed(tester, ink), isTrue);
    await gesture.up();
    await tester.pump();
    expect(level(tester, ink), 0);
  });

  testWidgets('按住超过 100ms 再松手立刻开始淡出', (tester) async {
    await tester.pumpWidget(
      host(
        MInkWell(onTap: () {}, child: const SizedBox(width: 100, height: 40)),
      ),
    );
    final finder = find.byType(MInkWell);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 300));
    expect(isPressed(tester, finder), isTrue);
    await gesture.up();
    await frames(tester);
    expect(level(tester, finder), inExclusiveRange(0, _mui.colors.fillHover.a));
    await tester.pumpAndSettle();
    expect(level(tester, finder), 0);
  });

  testWidgets('同时有长按时，按住 100–200ms 的点按也留满 100ms', (tester) async {
    await tester.pumpWidget(
      host(
        MInkWell(
          onTap: () {},
          onLongPress: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    final finder = find.byType(MInkWell);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 110));
    expect(isPressed(tester, finder), isTrue);
    await gesture.up();
    await frames(tester);
    expect(isPressed(tester, finder), isTrue, reason: '长按的取消不该截掉点按的最短显示');
    await tester.pumpAndSettle();
  });

  testWidgets('fade：按下立刻压内容透明度，松手淡回，不铺遮罩', (tester) async {
    await tester.pumpWidget(
      host(
        MInkWell.fade(
          onTap: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    final finder = find.byType(MInkWell);
    double opacity() => tester
        .widget<FadeTransition>(
          find.descendant(of: finder, matching: find.byType(FadeTransition)),
        )
        .opacity
        .value;
    final pressed = _mui.states.pressedContentOpacity;
    expect(
      find.descendant(of: finder, matching: find.byType(ColoredBox)),
      findsNothing,
    );
    expect(opacity(), 1);

    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump();
    expect(opacity(), pressed, reason: '按下立刻压暗，不渐变');

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 90));
    expect(opacity(), pressed, reason: '快速点按也至少压暗 100ms');
    await tester.pump(const Duration(milliseconds: 20));
    await frames(tester);
    expect(opacity(), inExclusiveRange(pressed, 1));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
  });

  testWidgets('嵌套时内层赢，外层抑制自己的高亮', (tester) async {
    await tester.pumpWidget(
      host(
        nested(
          outerTap: () {},
          inner: MInkWell(
            key: const ValueKey('inner'),
            onTap: () {},
            child: const SizedBox(width: 60, height: 60),
          ),
        ),
      ),
    );
    final outer = find.byKey(const ValueKey('outer'));
    final inner = find.byKey(const ValueKey('inner'));

    final gesture = await tester.startGesture(tester.getCenter(inner));
    await tester.pump(const Duration(milliseconds: 150));
    expect(isPressed(tester, inner), isTrue);
    expect(level(tester, outer), 0, reason: '内层按着的时候外层不该也亮');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(level(tester, inner), 0);
    expect(level(tester, outer), 0);
  });

  testWidgets('内层接手按压时外层遮罩立刻撤掉，不淡出', (tester) async {
    await tester.pumpWidget(
      host(
        nested(
          outerTap: null,
          outerLongPress: () {},
          inner: MInkWell(
            key: const ValueKey('inner'),
            onTap: () {},
            child: const SizedBox(width: 60, height: 60),
          ),
        ),
      ),
    );
    final outer = find.byKey(const ValueKey('outer'));
    final inner = find.byKey(const ValueKey('inner'));

    final gesture = await tester.startGesture(tester.getCenter(inner));
    await tester.pump();
    expect(isPressed(tester, outer), isTrue);

    await tester.pump(const Duration(milliseconds: 110));
    expect(isPressed(tester, inner), isTrue);
    expect(level(tester, outer), 0, reason: '外层被内层抑制时不该还在淡出');

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('外层淡出途中内层被按下，外层立刻归零', (tester) async {
    await tester.pumpWidget(
      host(
        nested(
          outerTap: () {},
          inner: MInkWell(
            key: const ValueKey('inner'),
            onTap: () {},
            child: const SizedBox(width: 40, height: 60),
          ),
        ),
      ),
    );
    final outer = find.byKey(const ValueKey('outer'));
    final inner = find.byKey(const ValueKey('inner'));

    await tester.tapAt(tester.getTopLeft(outer) + const Offset(10, 30));
    await tester.pump(const Duration(milliseconds: 110));
    await frames(tester);
    expect(level(tester, outer), inExclusiveRange(0, _mui.colors.fillHover.a));

    final gesture = await tester.startGesture(tester.getCenter(inner));
    await tester.pump(const Duration(milliseconds: 110));
    expect(isPressed(tester, inner), isTrue);
    expect(level(tester, outer), 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('内层点按后把自己移除或禁用，不在构建期间改外层', (tester) async {
    for (final disable in [false, true]) {
      var alive = true;
      await tester.pumpWidget(
        host(
          nested(
            outerTap: null,
            outerLongPress: () {},
            inner: StatefulBuilder(
              builder: (context, setState) => alive || disable
                  ? MInkWell(
                      key: const ValueKey('inner'),
                      enabled: alive,
                      onTap: () => setState(() => alive = false),
                      child: const SizedBox(width: 60, height: 60),
                    )
                  : const SizedBox(width: 60, height: 60),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('inner')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(level(tester, find.byKey(const ValueKey('outer'))), 0);
    }
  });

  testWidgets('按外层空白处只有外层亮', (tester) async {
    await tester.pumpWidget(
      host(
        nested(
          outerTap: () {},
          inner: MInkWell(
            key: const ValueKey('inner'),
            onTap: () {},
            child: const SizedBox(width: 40, height: 60),
          ),
        ),
      ),
    );
    final outer = find.byKey(const ValueKey('outer'));
    final gesture = await tester.startGesture(
      tester.getTopLeft(outer) + const Offset(10, 30),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(isPressed(tester, outer), isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('一个回调都不传时不吃指针，点击穿到下面', (tester) async {
    var belowTaps = 0;
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 100,
          height: 40,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => belowTaps++,
                  child: const ColoredBox(color: Color(0xFF123456)),
                ),
              ),
              const Positioned.fill(child: MInkWell(child: SizedBox())),
            ],
          ),
        ),
      ),
    );
    final finder = find.byType(MInkWell);
    await tester.tap(finder, warnIfMissed: false);
    await tester.pump();
    expect(belowTaps, 1);
    expect(level(tester, finder), 0);
  });

  testWidgets('enabled: false 不出反馈也不回调', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        MInkWell(
          enabled: false,
          onTap: () => taps++,
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    final finder = find.byType(MInkWell);
    await tester.tap(finder, warnIfMissed: false);
    await tester.pump();
    expect(taps, 0);
    expect(level(tester, finder), 0);
  });

  testWidgets('切换 enabled 或去掉 onTap 都不重建子树', (tester) async {
    var inits = 0;
    Future<void> mount(bool on, {required bool dropTap}) => tester.pumpWidget(
      host(
        MInkWell(
          enabled: on,
          onTap: on || !dropTap ? () {} : null,
          child: _Probe(onInit: () => inits++),
        ),
      ),
    );
    for (final dropTap in [false, true]) {
      await mount(true, dropTap: dropTap);
      await mount(false, dropTap: dropTap);
      await mount(true, dropTap: dropTap);
    }
    expect(inits, 1);
  });

  testWidgets(
    'changing between replacement fills and a media overlay keeps child state',
    (tester) async {
      var inits = 0;
      for (final overlay in [false, true, false]) {
        await tester.pumpWidget(
          host(
            MInkWell(
              onTap: () {},
              overlayColor: overlay ? MColors.white54 : null,
              backgroundColor: overlay ? null : _mui.colors.accent,
              child: _Probe(onInit: () => inits++),
            ),
          ),
        );
      }
      expect(inits, 1);
    },
  );

  testWidgets('按住时被禁用，松手不再回调', (tester) async {
    var taps = 0;
    Future<void> mount(bool enabled) => tester.pumpWidget(
      host(
        MInkWell(
          enabled: enabled,
          onTap: () => taps++,
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    await mount(true);
    final finder = find.byType(MInkWell);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 150));
    await mount(false);
    expect(level(tester, finder), 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('按住时禁用再恢复，松手也不回调', (tester) async {
    var taps = 0;
    Future<void> mount(bool enabled) => tester.pumpWidget(
      host(
        MInkWell(
          enabled: enabled,
          onTap: () => taps++,
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    await mount(true);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(MInkWell)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await mount(false);
    await tester.pump(const Duration(milliseconds: 50));
    await mount(true);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('长按被抢走后外层赢下点按，也要亮出按压', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        nested(
          outerTap: () => taps++,
          inner: MInkWell(
            key: const ValueKey('inner'),
            onLongPress: () {},
            child: const SizedBox(width: 60, height: 60),
          ),
        ),
      ),
    );
    final outer = find.byKey(const ValueKey('outer'));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('inner'))),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(level(tester, outer), 0);
    await gesture.up();
    var peak = 0.0;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (level(tester, outer) > peak) peak = level(tester, outer);
    }
    expect(taps, 1);
    expect(peak, _mui.colors.fillHover.a, reason: '真正触发 onTap 的那一层得有按压反馈');
    await tester.pumpAndSettle();
  });

  testWidgets('内外层一起被滚动取消时外层不闪', (tester) async {
    await tester.pumpWidget(
      host(
        ListView(
          children: [
            nested(
              outerTap: () {},
              inner: MInkWell(
                key: const ValueKey('inner'),
                onTap: () {},
                child: const SizedBox(width: 60, height: 60),
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final outer = find.byKey(const ValueKey('outer'));
    final inner = find.byKey(const ValueKey('inner'));
    final gesture = await tester.startGesture(tester.getCenter(inner));
    await tester.pump(const Duration(milliseconds: 150));
    expect(isPressed(tester, inner), isTrue);

    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(level(tester, outer), 0, reason: '外层不该在内层取消时闪一下');
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('取消（被外层滚动抢走）时撤掉高亮', (tester) async {
    await tester.pumpWidget(
      host(
        ListView(
          children: [
            MInkWell(
              onTap: () {},
              child: const SizedBox(width: 100, height: 200),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final finder = find.byType(MInkWell);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 150));
    expect(isPressed(tester, finder), isTrue);

    await gesture.moveBy(const Offset(0, -60));
    await frames(tester);
    expect(isPressed(tester, finder), isFalse, reason: '滚动抢走手势后不该还亮着');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(level(tester, finder), 0);
  });

  testWidgets('显式 overlayColor 直接决定按压覆盖色', (tester) async {
    await tester.pumpWidget(
      host(
        MInkWell(
          overlayColor: const Color(0xFF00FF00),
          onTap: () {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    final finder = find.byType(MInkWell);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump();
    expect(overlayColorOf(tester, finder), const Color(0xFF00FF00));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('固定高度下子节点撑满，不被顶到上边', (tester) async {
    await tester.pumpWidget(
      host(
        SizedBox(
          height: 32,
          child: MInkWell(
            onTap: () {},
            child: const Row(mainAxisSize: .min, children: [Text('胶囊')]),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(Row)).height, 32);
  });

  testWidgets('unhovered MInkWell does not mount TweenAnimationBuilder', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        MInkWell(onTap: () {}, child: const SizedBox(width: 100, height: 40)),
      ),
    );
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets(
    'viewport focus ring clipper avoids unnecessary reclip and unmounts safely',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final mounted = ValueNotifier(true);
      addTearDown(mounted.dispose);
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<bool>(
            valueListenable: mounted,
            builder: (_, show, _) => show
                ? SizedBox(
                    width: 120,
                    height: 100,
                    child: SingleChildScrollView(
                      controller: controller,
                      child: MInkWell(
                        onTap: () {},
                        child: const SizedBox(width: 80, height: 40),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final clip = find.descendant(
        of: find.byType(CompositedTransformFollower),
        matching: find.byType(ClipRect),
      );
      final clipper = tester.widget<ClipRect>(clip).clipper!;
      expect(clipper.shouldReclip(clipper), isFalse);

      mounted.value = false;
      await tester.pumpAndSettle();
      expect(clipper.getClip(const Size(88, 48)), Rect.zero);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('select and gameButtonA suppress key repeat activation', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        MInkWell(
          autofocus: true,
          onTap: () => taps++,
          child: const SizedBox(width: 80, height: 40),
        ),
      ),
    );
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.select,
      LogicalKeyboardKey.gameButtonA,
    ]) {
      final before = taps;
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.sendKeyUpEvent(key);
      expect(taps, before + 1, reason: key.debugName);
    }
  });

  testWidgets('removing onTap while held releases pressed highlight', (
    tester,
  ) async {
    Future<void> mount(bool hasTap) => tester.pumpWidget(
      host(
        MInkWell(
          onTap: hasTap ? () {} : null,
          onSecondaryTapAt: (_) {},
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    await mount(true);
    final finder = find.byType(MInkWell);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 150));
    expect(isPressed(tester, finder), isTrue);

    await mount(false);
    await tester.pumpAndSettle();
    expect(level(tester, finder), 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'SemanticsAction.tap works after disable-while-held, release and re-enable',
    (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      Future<void> mount(bool enabled) => tester.pumpWidget(
        host(
          MInkWell(
            enabled: enabled,
            onTap: () => taps++,
            child: const Text('Submit'),
          ),
        ),
      );
      await mount(true);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(MInkWell)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await mount(false);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 0);

      await mount(true);
      await tester.pumpAndSettle();
      tester.semantics.tap(find.semantics.byLabel('Submit'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      semantics.dispose();
    },
  );

  testWidgets(
    'semanticButton: false still exposes focus semantics when focusable',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        host(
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
      expect(
        tester.getSemantics(find.text('Custom')),
        matchesSemantics(
          label: 'Custom',
          isFocusable: true,
          isFocused: true,
          hasFocusAction: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    },
  );
}
