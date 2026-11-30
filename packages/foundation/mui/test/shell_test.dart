import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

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
const _list = ColoredBox(key: ValueKey('list'), color: Colors.white);
const _detail = ColoredBox(key: ValueKey('detail'), color: Colors.black);

void main() {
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
        MaterialApp(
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
      MaterialApp(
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
              TextButton(onPressed: () {}, child: const Text('After')),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(MNavRail)).width, 72);
    expect(find.byIcon(LucideIcons.star), findsOneWidget);
    expect(find.byType(Badge), findsOneWidget);
    final items = find.byType(MInkWell);
    expect(tester.getSize(items.at(0)), const Size(40, 40));
    expect(tester.getSize(items.at(1)), const Size(48, 36));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(items.at(1)));
    await tester.pump();
    final tooltip = tester
        .widgetList<Tooltip>(find.byType(Tooltip))
        .firstWhere(
          (item) => item.richMessage?.toPlainText().contains('Home') ?? false,
        );
    expect(tooltip.richMessage!.toPlainText(), contains('1'));
    await mouse.removePointer();
    final first = tester.widget<MInkWell>(items.at(1)).focusNode!;
    final second = tester.widget<MInkWell>(items.at(2)).focusNode!;
    first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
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
      MaterialApp(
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
      MFocusIndicator.highlight,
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
        MaterialApp(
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
        MaterialApp(
          home: MAdaptiveScaffold(
            destinations: _destinations,
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            body: MListDetail(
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
          MaterialApp(
            theme: ThemeData(platform: platform),
            themeAnimationStyle: AnimationStyle.noAnimation,
            home: Align(
              alignment: Alignment.topCenter,
              child: MWindowBar(
                leading: leading,
                title: const TextField(),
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
      await tester.drag(find.byType(TextField), const Offset(50, 0));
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

  testWidgets('scaffold switches navigation and snackbar clearance', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (width, type) in [
      (500.0, MGlassNavBar),
      (600.0, MNavRail),
      (840.0, MNavRail),
      (1200.0, MSidebar),
      (1600.0, MSidebar),
    ]) {
      tester.view.physicalSize = Size(width, 640);
      await tester.pumpWidget(
        MaterialApp(
          home: MAdaptiveScaffold(
            destinations: _destinations,
            selectedIndex: 0,
            onDestinationSelected: (_) {},
            body: _detail,
          ),
        ),
      );
      expect(find.byType(type), findsOneWidget);
      expect(
        tester.widget<MSnackbarHost>(find.byType(MSnackbarHost)).bottomInset,
        width < 600 ? MGlassNavBar.barExtent : 0,
      );
    }
  });

  testWidgets(
    'density debounces recent input, freezes gestures and honors preferences',
    (tester) async {
      final published = <MuiDensity>[];
      Future<void> show(MuiDensityPreference preference) => tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MAdaptiveRoot(
            preference: preference,
            onDensityChanged: published.add,
            child: child!,
          ),
          home: const SizedBox.expand(),
        ),
      );
      const delay = Duration(milliseconds: 300);
      const touch = MuiDensity.touch();
      const pointer = MuiDensity.pointer();
      await show(.auto);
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
      await show(.touch);
      await mouse.down(point);
      await mouse.up();
      await tester.pump(delay);
      expect(published, [touch, pointer, touch, pointer, touch]);
      await mouse.removePointer();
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
        MaterialApp(
          home: Align(
            child: ValueListenableBuilder<double>(
              valueListenable: contentWidth,
              builder: (context, width, child) => SizedBox(
                width: width,
                child: StatefulBuilder(
                  builder: (context, setState) => MAdaptiveScaffold(
                    destinations: _destinations,
                    selectedIndex: 0,
                    onDestinationSelected: (_) {},
                    collapsed: collapsed,
                    body: MListDetail(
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

  testWidgets(
    'density switch applies Material and mui geometry on the same frame',
    (tester) async {
      final touch = buildMuiTheme(brightness: .light);
      final pointer = buildMuiTheme(
        brightness: .light,
        density: const MuiDensity.pointer(),
      );
      Future<void> show(ThemeData data, AnimationStyle? style) =>
          tester.pumpWidget(
            MaterialApp(
              theme: data,
              themeAnimationStyle: style,
              home: Material(
                child: Column(
                  children: [
                    const Card(),
                    FilledButton(onPressed: () {}, child: const Text('Action')),
                    Builder(
                      builder: (context) => SizedBox(
                        key: const ValueKey('control'),
                        height: context.theme.density.controlMd,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
      void verify(ThemeData data, double height) {
        expect(
          Theme.of(tester.element(find.byType(Card))).cardTheme.shape,
          data.cardTheme.shape,
        );
        expect(
          Theme.of(tester.element(find.byType(FilledButton))).filledButtonTheme,
          data.filledButtonTheme,
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('control'))).height,
          height,
        );
      }

      await show(touch, null);
      verify(touch, 40);
      await show(pointer, MuiThemeAnimation.forDensityChange(touch, pointer));
      verify(pointer, 32);
      await tester.pump(const Duration(milliseconds: 100));
      verify(pointer, 32);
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
          accent: const MuiAccent.seeded(Colors.red),
        ),
      ),
      isNull,
    );
  });
}
