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
  group('MSidebar and MNavRail', () {
    testWidgets(
      'sidebar shows headings, footer, action label, and collapses to rail',
      (tester) async {
        var selected = -1;
        Widget build(bool collapsed) => MuiTestApp(
          home: Align(
            alignment: Alignment.centerLeft,
            child: MSidebar(
              destinations: _destinations,
              selectedIndex: 0,
              onDestinationSelected: (i) => selected = i,
              groupHeadings: const {0: 'Library'},
              footer: const Text('Settings'),
              collapsed: collapsed,
              newAction: MNavAction(
                icon: const Icon(LucideIcons.plus),
                tooltip: 'Write',
                onPressed: () {},
              ),
            ),
          ),
        );

        await tester.pumpWidget(build(false));
        expect(find.text('Library'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Write'), findsOneWidget);
        await tester.tap(find.text('Search'));
        expect(selected, 1);

        await tester.pumpWidget(build(true));
        expect(find.byType(MNavRail), findsOneWidget);
        expect(find.text('Library'), findsNothing);
        expect(find.text('Write'), findsNothing);
      },
    );

    testWidgets('Tab finishes sidebar before body', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(1200, 600);
      addTearDown(tester.view.reset);
      Widget btn(String label) => MButton(label: label, onPressed: () {});
      await tester.pumpWidget(
        MuiTestApp(
          home: _shell(
            collapsed: false,
            MListDetail(
              list: Column(children: [btn('a'), btn('b')]),
              detail: Column(children: [btn('c'), btn('d')]),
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

    testWidgets('rail shows badge, shortcut tooltip, and roving arrow focus', (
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
                onDestinationSelected: (i) => selected = i,
              ),
              MButton(variant: .plain, onPressed: () {}, label: 'After'),
            ],
          ),
        ),
      );
      expect(find.byIcon(LucideIcons.star), findsOneWidget);
      expect(find.byType(MBadge), findsOneWidget);

      final items = find.descendant(
        of: find.byType(MNavRail),
        matching: find.byType(MInkWell),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: tester.getCenter(items.at(0)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 501));
      expect(
        find.textContaining(RegExp(r'Home.*1'), findRichText: true),
        findsOneWidget,
      );

      final first = tester.widget<MInkWell>(items.at(0)).focusNode!;
      final second = tester.widget<MInkWell>(items.at(1)).focusNode!;
      first.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(second.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(selected, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(first.hasFocus || second.hasFocus, isFalse);
    });

    testWidgets('wrapped arrow navigation scrolls long destination lists', (
      tester,
    ) async {
      final selections = <int>[];
      await tester.pumpWidget(
        MuiTestApp(
          home: SizedBox(
            height: 160,
            child: MSidebar(
              destinations: [
                for (var i = 0; i < 20; i++)
                  MNavDestination(label: 'Dest $i', icon: Text('Icon $i')),
              ],
              selectedIndex: 0,
              onDestinationSelected: selections.add,
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      final last = find.text('Icon 19').hitTestable();
      expect(last, findsOneWidget);
      expect(Focus.of(tester.element(last)).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(selections, [19]);
    });
  });

  group('MListDetail and MSplitter', () {
    testWidgets('list width respects a custom maximum and reset width', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: MListDetail(
            list: _list,
            detail: _detail,
            listWidth: 420,
            maxListWidth: 380,
            defaultListWidth: 300,
          ),
        ),
      );
      expect(tester.getSize(find.byKey(_list.key!)).width, 380);
      final splitter = find.byType(MSplitter);
      await tester.tap(splitter);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(splitter);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_list.key!)).width, 300);
    });
    testWidgets('adapts between dual-pane and single-pane layouts', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var compactRequests = 0;
      Future<void> show(double width, {MSinglePane pane = .list}) async {
        tester.view.physicalSize = Size(width, 600);
        await tester.pumpWidget(
          MuiTestApp(
            home: _shell(
              collapsed: width < 1200,
              MListDetail(
                list: _list,
                detail: _detail,
                singlePane: pane,
                onNeedsCompact: () => compactRequests++,
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await show(1200);
      expect(find.byKey(_list.key!), findsOneWidget);
      expect(find.byKey(_detail.key!), findsOneWidget);
      expect(compactRequests, 0);

      await show(700);
      expect(find.byKey(_list.key!), findsOneWidget);
      expect(find.byKey(_detail.key!), findsNothing);
      expect(compactRequests, 1);

      await show(700, pane: .detail);
      expect(find.byKey(_detail.key!), findsOneWidget);
      expect(find.byKey(_list.key!), findsNothing);
    });

    testWidgets('splitter resizes via drag, keyboard, semantics, and reset', (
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
      await tester.drag(splitter, const Offset(50, 0));
      await tester.pump();
      expect(widths.last, greaterThan(320));
      final dragged = widths.last;

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(widths.last, dragged - 8);

      final slider = find.semantics.byPredicate(
        (n) => n.flagsCollection.isSlider,
      );
      tester.semantics.increase(slider);
      await tester.pump();
      expect(widths.last, dragged);

      await tester.tap(splitter);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(splitter);
      await tester.pump(const Duration(milliseconds: 300));
      expect(widths.last, 320);
    });
  });

  group('MWindowBar', () {
    testWidgets(
      'reserves platform insets and handles drag/double-tap outside controls',
      (tester) async {
        var drags = 0;
        var doubles = 0;
        const leading = SizedBox(width: 30, child: Text('L'));
        const action = SizedBox(width: 50, child: Text('A'));

        for (final (platform, left, right) in [
          (TargetPlatform.macOS, 80, 0),
          (TargetPlatform.windows, 0, 138),
          (TargetPlatform.linux, 0, 0),
        ]) {
          final bar = MWindowBar(
            leading: leading,
            title: const MField(),
            actions: const [action],
            onDragStart: (_) => drags++,
            onDoubleTap: () => doubles++,
          );
          expect(
            bar.preferredSize,
            const Size.fromHeight(MWindowBar.defaultHeight),
          );
          await tester.pumpWidget(
            MuiTestApp(
              platform: platform,
              themeAnimationStyle: AnimationStyle.noAnimation,
              home: MScaffold(appBar: bar, body: const SizedBox.expand()),
            ),
          );
          expect(tester.getTopLeft(find.byWidget(leading)).dx, left);
          expect(tester.getTopRight(find.byWidget(action)).dx, 800 - right);
        }

        await tester.drag(find.byWidget(action), const Offset(-50, 0));
        await tester.drag(find.byType(MField), const Offset(50, 0));
        expect(drags, 0);

        const blank = Offset(640, 20);
        await tester.dragFrom(blank, const Offset(40, 0));
        expect(drags, 1);

        await tester.tapAt(blank);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(blank);
        await tester.pump(const Duration(milliseconds: 300));
        expect(doubles, 1);
      },
    );

    testWidgets(
      'supports custom 48px height, leading region, macOS inset absorption, Windows right inset, and drag hit-testing',
      (tester) async {
        var drags = 0;
        var doubles = 0;
        var regionButtonTaps = 0;
        const leading = SizedBox(width: 30, child: Text('L'));
        const action = SizedBox(width: 50, child: Text('A'));

        MWindowBar buildBar({
          double regionWidth = 240,
          Widget? regionChild,
          Color? regionColor,
        }) => MWindowBar(
          height: 48,
          leadingRegion: MWindowBarLeadingRegion(
            width: regionWidth,
            color: regionColor,
            child: regionChild,
          ),
          leading: leading,
          title: const MField(),
          actions: const [action],
          onDragStart: (_) => drags++,
          onDoubleTap: () => doubles++,
        );

        final bar = buildBar(
          regionChild: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: MIconButton(
              icon: const Icon(LucideIcons.panelLeft),
              onPressed: () => regionButtonTaps++,
            ),
          ),
        );
        expect(bar.preferredSize, const Size.fromHeight(48));

        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: TargetPlatform.macOS,
            themeAnimationStyle: AnimationStyle.noAnimation,
            home: MScaffold(appBar: bar, body: const SizedBox.expand()),
          ),
        );
        expect(tester.getSize(find.byType(MWindowBar)).height, 48);
        // Leading region absorbs macOS 80px traffic-light inset; bar content starts at 240.
        expect(tester.getTopLeft(find.byWidget(leading)).dx, 240);
        expect(tester.getTopRight(find.byWidget(action)).dx, 800);

        final theme = MuiTheme.of(tester.element(find.byType(MWindowBar)));
        final regionBoxes = tester
            .widgetList<ColoredBox>(
              find.descendant(
                of: find.byType(MWindowBar),
                matching: find.byType(ColoredBox),
              ),
            )
            .where((box) => box.color == theme.colors.fillSubtle);
        expect(regionBoxes, isNotEmpty);

        // Drag and double-tap work in the leading region blank space (including traffic-light area).
        const regionBlank = Offset(100, 24);
        await tester.dragFrom(regionBlank, const Offset(40, 0));
        expect(drags, 1);
        await tester.tapAt(regionBlank);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(regionBlank);
        await tester.pump(const Duration(milliseconds: 300));
        expect(doubles, 1);

        // Drag and double-tap also work in the main bar blank space.
        const mainBlank = Offset(640, 24);
        await tester.dragFrom(mainBlank, const Offset(40, 0));
        expect(drags, 2);
        await tester.tapAt(mainBlank);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(mainBlank);
        await tester.pump(const Duration(milliseconds: 300));
        expect(doubles, 2);

        // Interactive button inside leading region handles tap and blocks window drag/double-tap.
        final regionButton = find.byIcon(LucideIcons.panelLeft);
        await tester.tap(regionButton);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tap(regionButton);
        await tester.pump(const Duration(milliseconds: 300));
        expect(regionButtonTaps, 2);
        expect(doubles, 2);
        await tester.drag(regionButton, const Offset(-30, 0));
        expect(drags, 2);

        // Leading region narrower than macOS 80px still keeps bar content clear of traffic lights.
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: TargetPlatform.macOS,
            themeAnimationStyle: AnimationStyle.noAnimation,
            home: MScaffold(
              appBar: buildBar(regionWidth: 48),
              body: const SizedBox.expand(),
            ),
          ),
        );
        expect(tester.getTopLeft(find.byWidget(leading)).dx, 80);

        // Windows preserves the 138px caption-button right inset alongside the leading region.
        const brand = Align(
          alignment: Alignment.centerLeft,
          child: Text('Moodiary'),
        );
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: TargetPlatform.windows,
            themeAnimationStyle: AnimationStyle.noAnimation,
            home: MScaffold(
              appBar: buildBar(regionWidth: 240, regionChild: brand),
              body: const SizedBox.expand(),
            ),
          ),
        );
        expect(tester.getTopLeft(find.text('Moodiary')).dx, 0);
        expect(tester.getTopLeft(find.byWidget(leading)).dx, 240);
        expect(tester.getTopRight(find.byWidget(action)).dx, 800 - 138);
      },
    );
  });
}
