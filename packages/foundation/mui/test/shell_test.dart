import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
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

  testWidgets('glass bar tints its action icon with primary', (tester) async {
    await tester.pumpWidget(
      MuiTestApp(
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
            action: MNavAction(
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
    expect(IconTheme.of(tester.element(action)).color, colors.accent);
    expect(
      find.ancestor(of: action, matching: find.byType(MGlassContainer)),
      findsOneWidget,
    );
    expect(tester.widget<Text>(find.text('Home')).style?.color, colors.text);
    expect(tester.widget<Text>(find.text('Me')).style?.color, colors.textMuted);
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
              newAction: MNavAction(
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
      final ink = tester.widget<MInkWell>(
        find.ancestor(of: action, matching: find.byType(MInkWell)).first,
      );
      expect(ink.backgroundColor, context.theme.colors.accent);
      expect(ink.hoverColor, context.theme.colors.accentHover);
      expect(ink.pressedColor, context.theme.colors.accentPressed);
      final destination = tester.widget<MInkWell>(
        find
            .ancestor(
              of: find.byIcon(LucideIcons.star),
              matching: find.byType(MInkWell),
            )
            .first,
      );
      expect(destination.backgroundColor, context.theme.colors.selected);
      expect(IconTheme.of(context).color, context.theme.colors.onAccent);
      expect(find.text('Write'), collapsed ? findsNothing : findsOneWidget);
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets('rail hints open beside the rail ($direction)', (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          builder: (_, child) =>
              Directionality(textDirection: direction, child: child!),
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
        home: Row(
          children: [
            MNavRail(
              destinations: _destinations,
              selectedIndex: 0,
              onDestinationSelected: (index) => selected = index,
              newAction: MNavAction(
                icon: const Text('+'),
                tooltip: 'New',
                onPressed: () {},
              ),
            ),
            MButton(variant: .plain, onPressed: () {}, label: 'After'),
          ],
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
        textScaler: TextScaler.linear(scale),
        home: Align(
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
      expect(tester.getSize(splitter).width, MSplitter.hitWidth);
      expect(MSplitter.hitWidth, greaterThanOrEqualTo(16));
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

  testWidgets(
    'widened splitter strip accepts off-center touch drag without intercepting adjacent pane taps',
    (tester) async {
      final widths = <double>[];
      var listTaps = 0;
      var detailTaps = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: MListDetail(
            list: Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => listTaps++,
                child: const SizedBox(
                  key: ValueKey('list-edge'),
                  width: 32,
                  height: 60,
                ),
              ),
            ),
            detail: Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => detailTaps++,
                child: const SizedBox(
                  key: ValueKey('detail-edge'),
                  width: 32,
                  height: 60,
                ),
              ),
            ),
            onListWidthChanged: widths.add,
          ),
        ),
      );

      final splitter = find.byType(MSplitter);
      final center = tester.getCenter(splitter);
      // 7px off-center is inside the widened 20px strip, outside the 8px mouse core.
      final leftWing = center - const Offset(7, 0);
      final rightWing = center + const Offset(7, 0);

      // Tapping and clicking adjacent edge controls inside the outer wings still hits them.
      await tester.tapAt(leftWing);
      await tester.tapAt(leftWing, kind: PointerDeviceKind.mouse);
      await tester.tapAt(rightWing);
      await tester.pump();
      expect(listTaps, 2);
      expect(detailTaps, 1);

      // Mouse drag starting in the outer wing (outside the 8px cursor core)
      // does not steal drags from adjacent pane content.
      await tester.dragFrom(
        rightWing,
        const Offset(40, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(widths, isEmpty);

      // Mouse drag inside the 8px cursor core resizes the splitter.
      await tester.dragFrom(
        center,
        const Offset(20, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(widths, isNotEmpty);
      final afterMouse = widths.last;
      expect(afterMouse, greaterThan(320));

      // Touch horizontal drag starting in the outer wing resizes the splitter.
      await tester.dragFrom(
        tester.getCenter(splitter) + const Offset(7, 0),
        const Offset(40, 0),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(widths.last, greaterThan(afterMouse));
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
      expect(tester.getSize(find.byType(MSplitter)).width, MSplitter.hitWidth);
    },
  );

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
                newAction: MNavAction(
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
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: Row(
          children: [
            MSidebar(
              destinations: _destinations,
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              newAction: const MNavAction(
                icon: Icon(LucideIcons.plus),
                tooltip: 'New',
              ),
            ),
          ],
        ),
      ),
    );
    final disabledPlus = tester.element(find.byIcon(LucideIcons.plus));
    expect(
      IconTheme.of(disabledPlus).color,
      disabledPlus.theme.disabledForeground,
    );
    final disabledInk = tester.widget<MInkWell>(
      find.ancestor(
        of: find.byIcon(LucideIcons.plus),
        matching: find.byType(MInkWell),
      ),
    );
    expect(disabledInk.backgroundColor, disabledPlus.theme.disabledFill);
  });

  testWidgets('an expanded sidebar only hints destinations with a shortcut', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MSidebar(
          destinations: _destinations,
          selectedIndex: 0,
          onDestinationSelected: (_) {},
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

  testWidgets(
    'window bar forwards double-tap from title and implements PreferredSizeWidget',
    (tester) async {
      var doubles = 0;
      final bar = MWindowBar(
        title: const Text('Document'),
        onDoubleTap: () => doubles++,
      );
      expect(bar, isA<PreferredSizeWidget>());
      expect(bar.preferredSize, const Size.fromHeight(MWindowBar.height));

      await tester.pumpWidget(
        MuiTestApp(
          platform: TargetPlatform.linux,
          home: MScaffold(appBar: bar, body: const SizedBox.expand()),
        ),
      );
      final titleCenter = tester.getCenter(find.text('Document'));
      await tester.tapAt(titleCenter);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(titleCenter);
      await tester.pump(const Duration(milliseconds: 300));
      expect(doubles, 1);
    },
  );

  testWidgets(
    'window bar double-click in an interactive MField title selects word without maximizing',
    (tester) async {
      var doubles = 0;
      final controller = TextEditingController(text: 'hello world');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          platform: TargetPlatform.linux,
          home: Align(
            alignment: Alignment.topCenter,
            child: MWindowBar(
              title: MField(controller: controller),
              onDoubleTap: () => doubles++,
            ),
          ),
        ),
      );
      final editable = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final wordCenter = editable.localToGlobal(
        editable.getLocalRectForCaret(const TextPosition(offset: 2)).center,
      );
      await tester.tapAt(wordCenter, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(wordCenter, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(doubles, 0);
      expect(controller.selection.textInside(controller.text), 'hello');
    },
  );

  testWidgets('splitter exposes slider semantics and keyboard focus ring', (
    tester,
  ) async {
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
    final semantics = tester.getSemantics(splitter);
    expect(
      semantics,
      isSemantics(
        isSlider: true,
        isFocusable: true,
        hasFocusAction: true,
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    expect(semantics.value, isNotEmpty);

    // Semantic increase/decrease actions adjust width.
    final sliderNode = find.semantics.byPredicate(
      (node) => node.flagsCollection.isSlider,
    );
    tester.semantics.increase(sliderNode);
    await tester.pump();
    expect(widths.last, 328);
    tester.semantics.decrease(sliderNode);
    await tester.pump();
    expect(widths.last, 320);

    // Keyboard focus shows the focus ring using colors.focus.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final theme = tester.element(splitter).theme;
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: splitter, matching: find.byType(DecoratedBox)).first,
    );
    final decoration = box.decoration as BoxDecoration;
    expect(
      decoration.border,
      Border.all(color: theme.colors.focus, width: theme.borders.focusRing),
    );
  });

  testWidgets(
    'MListDetail avoids zero-width overflow on the frame onNeedsCompact fires',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(240, 600);
      addTearDown(tester.view.reset);
      var requests = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: MListDetail(
            list: const Text('List'),
            detail: const Row(
              children: [
                SizedBox(width: 100, child: Text('Detail A')),
                SizedBox(width: 100, child: Text('Detail B')),
              ],
            ),
            onNeedsCompact: () => requests++,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(requests, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'sidebar keeps index 0 tab-focusable when selectedIndex is out of range and scales action with density',
    (tester) async {
      for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: Align(
              alignment: Alignment.topLeft,
              child: MSidebar(
                destinations: _destinations,
                selectedIndex: -1,
                onDestinationSelected: (_) {},
                newAction: MNavAction(
                  icon: const Icon(LucideIcons.plus),
                  tooltip: 'Write',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        );
        final actionInk = find
            .ancestor(
              of: find.byIcon(LucideIcons.plus),
              matching: find.byType(MInkWell),
            )
            .first;
        expect(tester.getSize(actionInk).height, density.controlMd);

        // Tabbing enters newAction then first destination even though selectedIndex == -1.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          Focus.of(tester.element(find.text('Home'))).hasPrimaryFocus,
          isTrue,
        );
      }
    },
  );
}
