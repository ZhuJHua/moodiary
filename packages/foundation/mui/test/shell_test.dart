import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/glass/glass_nav_bar.dart' as glass;
import 'package:mui/testing.dart';

const _destinations = [
  MNavDestination(
    icon: Icon(LucideIcons.house),
    selectedIcon: Icon(LucideIcons.star),
    label: 'Home',
    badge: Text('3'),
    shortcut: SingleActivator(LogicalKeyboardKey.digit1),
  ),
  MNavDestination(icon: Icon(LucideIcons.search), label: 'Search'),
];
const _list = ColoredBox(key: ValueKey('list'), color: MColors.white);
const _detail = ColoredBox(key: ValueKey('detail'), color: MColors.black);

Widget _shell(Widget body, {required bool collapsed}) => Row(
  children: [
    MSidebar(
      destinations: _destinations,
      selectedIndex: 0,
      onDestinationSelected: (_) {},
      collapsed: collapsed,
    ),
    Expanded(child: body),
  ],
);

void main() {
  testWidgets('Tab finishes the sidebar before entering the body', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 600);
    addTearDown(tester.view.reset);
    Widget action(String label) => MButton(label: label, onPressed: () {});
    await tester.pumpWidget(
      MuiTestApp(
        home: _shell(
          collapsed: false,
          MListDetail(
            list: Column(children: [action('a'), action('b')]),
            detail: Column(children: [action('c'), action('d')]),
          ),
        ),
      ),
    );
    final order = <String>[];
    for (var step = 0; step < 6; step++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      for (final label in ['Home', 'a', 'b', 'c', 'd']) {
        if (Focus.of(tester.element(find.text(label))).hasPrimaryFocus) {
          order.add(label);
        }
      }
    }
    expect(order, ['Home', 'a', 'b', 'c', 'd']);
  });

  testWidgets('glass bar tints its action icon with the accent', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        accent: const MuiAccent.seeded(Color(0xFF3E63DD)),
        home: Align(
          alignment: Alignment.bottomCenter,
          child: MGlassNavBar(
            destinations: const [
              MGlassNavDestination(
                icon: Icon(LucideIcons.house),
                label: 'Home',
              ),
              MGlassNavDestination(icon: Icon(LucideIcons.user), label: 'Me'),
            ],
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            action: MGlassNavAction(
              icon: const Icon(LucideIcons.plus),
              tooltip: 'Write',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    final action = find.byIcon(LucideIcons.plus);
    final colors = tester.element(action).theme.colors;
    expect(IconTheme.of(tester.element(action)).color, colors.accentText);
    expect(
      find.ancestor(of: action, matching: find.byType(MGlassContainer)),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text('Home')).style?.color,
      glass.selectedLabelColor(colors),
    );
    expect(tester.widget<Text>(find.text('Me')).style?.color, colors.text);
  });

  test('selected glass label clears 4.5:1 on the indicator pill', () {
    double ratio(Color a, Color b) {
      final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
      return x > y ? x / y : y / x;
    }

    for (final brightness in Brightness.values) {
      for (final seed in [null, ...kAccentSwatches]) {
        final colors = buildMuiTheme(
          brightness: brightness,
          accent: seed == null
              ? const MuiAccent.neutral()
              : MuiAccent.seeded(seed),
        ).colors;
        final pill = Color.alphaBlend(
          colors.text.withValues(alpha: .16),
          colors.background,
        );
        expect(
          ratio(glass.selectedLabelColor(colors), pill),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness $seed',
        );
      }
    }
  });

  testWidgets('expanded sidebar labels its new action', (tester) async {
    for (final collapsed in [false, true]) {
      await tester.pumpWidget(
        MuiTestApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: MSidebar(
              destinations: _destinations,
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              collapsed: collapsed,
              newAction: MGlassNavAction(
                icon: const Icon(LucideIcons.plus),
                tooltip: 'Write',
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      final action = find.byIcon(LucideIcons.plus);
      final context = tester.element(action);
      final box = find
          .ancestor(of: action, matching: find.byType(DecoratedBox))
          .first;
      final decoration =
          tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
      expect(decoration.color, context.theme.colors.accent);
      expect(IconTheme.of(context).color, context.theme.colors.onAccent);
      expect(find.text('Write'), collapsed ? findsNothing : findsOneWidget);
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets('rail hints open beside the rail ($direction)', (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          builder: (_, child) => MInputScope(
            child: Directionality(textDirection: direction, child: child!),
          ),
          home: Align(
            alignment: AlignmentDirectional.topStart,
            child: MSidebar(
              destinations: _destinations,
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              collapsed: true,
            ),
          ),
        ),
      );
      final item = tester.getRect(find.byIcon(LucideIcons.search));
      final mouse = await tester.createGesture(kind: .mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(item.center);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final hint = tester.getRect(find.text('Search'));
      expect(hint.center.dy, moreOrLessEquals(item.center.dy, epsilon: 1));
      if (direction == TextDirection.ltr) {
        expect(hint.left, greaterThan(item.right));
      } else {
        expect(hint.right, lessThan(item.left));
      }
    });
  }

  testWidgets('window bar drags from a text title', (tester) async {
    var drags = 0;
    await tester.pumpWidget(
      MuiTestApp(
        platform: TargetPlatform.linux,
        home: Align(
          alignment: Alignment.topCenter,
          child: MWindowBar(
            title: const Text('Title'),
            actions: const [SizedBox(width: 50, child: Text('A'))],
            onDragStart: (_) => drags++,
          ),
        ),
      ),
    );
    expect(tester.getTopRight(find.text('A')).dx, 800);
    await tester.drag(find.text('Title'), const Offset(40, 0));
    expect(drags, 1);
  });

  for (final rail in [false, true]) {
    testWidgets('wrapped keyboard focus scrolls destinations (rail=$rail)', (
      tester,
    ) async {
      final destinations = List.generate(
        20,
        (index) => MNavDestination(
          label: 'Destination $index',
          icon: Text('Icon $index'),
        ),
      );
      final selections = <int>[];
      await tester.pumpWidget(
        MuiTestApp(
          home: Align(
            child: SizedBox(
              height: 160,
              child: MSidebar(
                collapsed: rail,
                destinations: destinations,
                selectedIndex: 0,
                onDestinationSelected: selections.add,
              ),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      for (final (key, index) in [
        (LogicalKeyboardKey.arrowUp, 19),
        (LogicalKeyboardKey.arrowDown, 0),
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        final target = find.text('Icon $index').hitTestable();
        expect(target, findsOneWidget);
        expect(Focus.of(tester.element(target)).hasPrimaryFocus, isTrue);
      }
      expect(selections, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(selections, [0]);
    });
  }

  testWidgets('rail geometry, selection, shortcut and roving Tab stop', (
    tester,
  ) async {
    var selected = -1;
    await tester.pumpWidget(
      MuiTestApp(
        home: MInputScope(
          child: Row(
            children: [
              MNavRail(
                destinations: _destinations,
                selectedIndex: 0,
                onDestinationSelected: (index) => selected = index,
                newAction: MGlassNavAction(
                  icon: const Text('+'),
                  tooltip: 'New',
                  onPressed: () {},
                ),
              ),
              MButton(variant: .plain, onPressed: () {}, label: 'After'),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(MNavRail)).width, 72);
    expect(find.byIcon(LucideIcons.star), findsOneWidget);
    expect(find.byType(MBadge), findsOneWidget);
    final items = find.byType(MInkWell);
    expect(tester.getSize(items.at(0)), const Size(40, 40));
    expect(tester.getSize(items.at(1)), const Size(48, 36));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(items.at(1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 501));
    expect(
      find.textContaining(RegExp(r'Home.*1'), findRichText: true),
      findsOneWidget,
    );
    await mouse.removePointer();
    final first = tester.widget<MInkWell>(items.at(1)).focusNode!;
    final second = tester.widget<MInkWell>(items.at(2)).focusNode!;
    first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(selected, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(first.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(second.hasFocus, isFalse);
    expect(first.hasFocus, isFalse);
  });

  testWidgets('sidebar groups, growing rows, footer and controlled collapse', (
    tester,
  ) async {
    Future<void> show(bool collapsed, double scale) => tester.pumpWidget(
      MuiTestApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Align(
            alignment: Alignment.centerLeft,
            child: MSidebar(
              destinations: _destinations,
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              groupHeadings: const {0: 'Library'},
              footer: const Text('Settings'),
              collapsed: collapsed,
            ),
          ),
        ),
      ),
    );
    await show(false, 1);
    expect(tester.getSize(find.byType(MSidebar)).width, 240);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(tester.getSize(find.byType(MInkWell).first).height, 32);
    expect(
      tester.widget<MInkWell>(find.byType(MInkWell).first).focusIndicator,
      MFocusIndicator.inset,
    );
    await show(false, 3);
    expect(tester.getSize(find.byType(MInkWell).first).height, greaterThan(32));
    await show(true, 1);
    expect(find.byType(MNavRail), findsOneWidget);
    expect(find.text('Library'), findsNothing);
  });

  testWidgets(
    'splitter drag, physical pixel, keyboard step and double-click reset',
    (tester) async {
      final widths = <double>[];
      await tester.pumpWidget(
        MuiTestApp(
          home: MListDetail(
            list: _list,
            detail: _detail,
            onListWidthChanged: widths.add,
          ),
        ),
      );
      final splitter = find.byType(MSplitter);
      expect(tester.getSize(splitter).width, 8);
      expect(
        tester
            .getSize(
              find.descendant(of: splitter, matching: find.byType(Container)),
            )
            .width,
        1 / tester.view.devicePixelRatio,
      );
      await tester.drag(splitter, const Offset(50, 0));
      await tester.pump();
      expect(widths.last, greaterThan(320));
      final dragged = widths.last;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(widths.last, dragged - 8);
      await tester.tap(splitter);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(splitter);
      await tester.pump(const Duration(milliseconds: 300));
      expect(widths.last, 320);
    },
  );

  testWidgets('actual pane budgets and compact requests at breakpoints', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var requests = 0;
    Future<void> show(
      double width, {
      double? requested,
      MSinglePane pane = MSinglePane.list,
    }) async {
      tester.view.physicalSize = Size(width, 600);
      await tester.pumpWidget(
        MuiTestApp(
          home: _shell(
            collapsed: width < 1200,
            MListDetail(
              list: _list,
              detail: _detail,
              listWidth: requested,
              singlePane: pane,
              onNeedsCompact: () => requests++,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    double widthOf(Widget pane) => tester.getSize(find.byKey(pane.key!)).width;
    await show(1200);
    expect(widthOf(_list), 360);
    expect(widthOf(_detail), 600);
    await show(840);
    expect(widthOf(_list), 320);
    expect(widthOf(_detail), 448);
    await show(840, requested: 500);
    expect(widthOf(_list), 368);
    expect(widthOf(_detail), 400);
    await show(700);
    expect(widthOf(_list), 628);
    expect(find.byKey(_detail.key!), findsNothing);
    expect(requests, 1);
    await show(700, pane: MSinglePane.detail);
    expect(widthOf(_detail), 628);
    expect(requests, 1);
  });

  testWidgets(
    'window bar reserves physical platform insets and isolates controls',
    (tester) async {
      var drags = 0;
      var doubles = 0;
      const leading = SizedBox(width: 30, child: Text('L'));
      const action = SizedBox(width: 50, child: Text('A'));
      for (final (platform, left, right) in [
        (TargetPlatform.macOS, 72, 0),
        (TargetPlatform.windows, 0, 138),
        (TargetPlatform.linux, 0, 0),
      ]) {
        await tester.pumpWidget(
          MuiTestApp(
            platform: platform,
            themeAnimationStyle: AnimationStyle.noAnimation,
            home: Align(
              alignment: Alignment.topCenter,
              child: MWindowBar(
                leading: leading,
                title: const MField(),
                actions: const [action],
                onDragStart: (_) => drags++,
                onDoubleTap: () => doubles++,
              ),
            ),
          ),
        );
        expect(tester.getSize(find.byType(MWindowBar)).height, 40);
        expect(tester.getTopLeft(find.byWidget(leading)).dx, left);
        expect(tester.getTopRight(find.byWidget(action)).dx, 800 - right);
      }
      await tester.drag(find.byWidget(action), const Offset(-50, 0));
      expect(drags, 0);
      await tester.drag(find.byType(MField), const Offset(50, 0));
      expect(drags, 0);
      const blank = Offset(640, 20);
      await tester.dragFrom(blank, const Offset(40, 0));
      expect(drags, 1);
      await tester.tapAt(blank);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(blank);
      expect(doubles, 1);
      await tester.pump(const Duration(milliseconds: 300));
    },
  );

  testWidgets('density debounces recent input and freezes during gestures', (
    tester,
  ) async {
    final published = <MuiDensity>[];
    Future<void> show() => tester.pumpWidget(
      MuiTestApp(
        builder: (context, child) =>
            MAdaptiveRoot(onDensityChanged: published.add, child: child!),
        home: const SizedBox.expand(),
      ),
    );
    const delay = Duration(milliseconds: 300);
    const touch = MuiDensity.touch();
    const pointer = MuiDensity.pointer();
    await show();
    await tester.pump(delay);
    expect(published, [touch]);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    const point = Offset(40, 40);
    await mouse.addPointer(location: point);
    await mouse.moveTo(point + const Offset(1, 0));
    await tester.pump(delay);
    expect(published, [touch]);
    final trackpad = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await trackpad.panZoomStart(point);
    await trackpad.panZoomUpdate(point, pan: const Offset(5, 0), scale: 1.2);
    await trackpad.panZoomEnd();
    await tester.pump(delay);
    expect(published, [touch]);
    void scroll() => tester.binding.handlePointerEvent(
      const PointerScrollEvent(position: point, scrollDelta: Offset(0, 10)),
    );
    scroll();
    await tester.pump(delay);
    expect(published, [touch, pointer]);
    final pen = await tester.createGesture(kind: PointerDeviceKind.stylus);
    await pen.addPointer(location: point);
    await pen.moveTo(point + const Offset(2, 0));
    await tester.pump(delay);
    expect(published, [touch, pointer]);
    await pen.down(point);
    await pen.up();
    await pen.removePointer();
    await tester.pump(delay);
    expect(published, [touch, pointer]);
    await tester.tapAt(point);
    await tester.pump(delay);
    expect(published, [touch, pointer, touch]);
    await mouse.down(point);
    await tester.pump(delay);
    expect(published, [touch, pointer, touch]);
    await mouse.up();
    await tester.pump(delay);
    expect(published, [touch, pointer, touch, pointer]);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 100));
    await mouse.down(point);
    await mouse.up();
    await tester.pump(delay);
    expect(published, [touch, pointer, touch, pointer]);
    await tester.tapAt(point);
    await tester.pump(delay);
    expect(published, [touch, pointer, touch, pointer, touch]);
    await mouse.removePointer();
  });

  testWidgets(
    'compact request preserves the mounted detail while the host collapses its sidebar',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 600);
      addTearDown(tester.view.reset);
      var collapsed = false;
      final detailKey = GlobalKey();
      final contentWidth = ValueNotifier(1200.0);
      addTearDown(contentWidth.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          home: Align(
            child: ValueListenableBuilder<double>(
              valueListenable: contentWidth,
              builder: (context, width, child) => SizedBox(
                width: width,
                child: StatefulBuilder(
                  builder: (context, setState) => _shell(
                    collapsed: collapsed,
                    MListDetail(
                      list: _list,
                      detail: SizedBox.expand(key: detailKey),
                      onNeedsCompact: () => setState(() => collapsed = true),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final original = detailKey.currentContext;
      contentWidth.value = 900;
      await tester.pump();
      await tester.pump();
      expect(collapsed, isTrue);
      expect(find.byType(MNavRail), findsOneWidget);
      expect(detailKey.currentContext, same(original));
      expect(tester.getSize(find.byType(MSplitter)).width, 8);
    },
  );

  test('only density projections skip theme animation', () {
    final touch = buildMuiTheme(brightness: .light);
    final pointer = buildMuiTheme(
      brightness: .light,
      density: const MuiDensity.pointer(),
    );
    expect(
      MuiThemeAnimation.forDensityChange(touch, pointer),
      const AnimationStyle(duration: Duration.zero),
    );
    expect(MuiThemeAnimation.forDensityChange(touch, touch), isNull);
    final otherPlatform = touch.platform == TargetPlatform.macOS
        ? TargetPlatform.iOS
        : TargetPlatform.macOS;
    expect(
      MuiThemeAnimation.forDensityChange(
        touch,
        pointer.copyWith(platform: otherPlatform),
      ),
      isNull,
    );
    expect(
      MuiThemeAnimation.forDensityChange(
        touch,
        buildMuiTheme(brightness: .dark, density: const MuiDensity.pointer()),
      ),
      isNull,
    );
    expect(
      MuiThemeAnimation.forDensityChange(
        touch,
        buildMuiTheme(
          brightness: .light,
          density: const MuiDensity.pointer(),
          accent: const MuiAccent.seeded(Color(0xFFF44336)),
        ),
      ),
      isNull,
    );
  });

  testWidgets('navigation paints into the safe area and tints its action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(1200, 800),
            padding: EdgeInsets.fromLTRB(40, 24, 30, 20),
          ),
          child: Row(
            children: [
              MSidebar(
                destinations: _destinations,
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                newAction: MGlassNavAction(
                  icon: const Icon(LucideIcons.plus),
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final surface = tester.getRect(
      find.descendant(
        of: find.byType(MSidebar),
        matching: find.byType(MSurface),
      ),
    );
    expect(surface.topLeft, Offset.zero);
    expect(surface.width, MSidebar.width + 40);
    expect(
      tester.getTopLeft(find.byType(MInkWell).first),
      const Offset(48, 32),
    );
    final plus = tester.element(find.byIcon(LucideIcons.plus));
    expect(IconTheme.of(plus).color, plus.theme.colors.onAccent);
    expect(tester.getSize(find.byIcon(LucideIcons.plus)), const Size(20, 20));
    expect(tester.getSize(find.byIcon(LucideIcons.search)).height, 20);
  });

  testWidgets('an expanded sidebar only hints destinations with a shortcut', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MInputScope(
          child: MSidebar(
            destinations: _destinations,
            selectedIndex: 0,
            onDestinationSelected: (_) {},
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('Search')));
    addTearDown(mouse.removePointer);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 501));
    expect(find.text('Search'), findsOneWidget);
    await mouse.moveTo(tester.getCenter(find.text('Home')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 501));
    expect(
      find.textContaining(RegExp(r'Home.*1'), findRichText: true),
      findsOneWidget,
    );
  });
}
