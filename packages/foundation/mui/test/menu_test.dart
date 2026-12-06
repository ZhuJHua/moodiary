import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/basic/menu_panel.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('root menu paints the local dark theme', (tester) async {
    final dark = buildMuiTheme(brightness: .dark);
    await tester.pumpWidget(
      MuiTestApp(
        home: MuiTheme(
          data: dark,
          child: const Center(child: Text('Anchor')),
        ),
      ),
    );
    final result = MMenu.show<int>(
      anchorContext: tester.element(find.text('Anchor')),
      entries: const [MMenuEntry(value: 1, label: 'Choose')],
    );
    await tester.pumpAndSettle();
    final item = tester.element(find.text('Choose'));
    expect(item.theme.brightness, dark.brightness);
    expect(MSurface.backgroundColorOf(item), dark.colors.raised);
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    expect(await result, 1);
  });

  testWidgets('menu button only forwards non-null results', (tester) async {
    final selections = <int?>[];
    var leafCalls = 0;
    await tester.pumpWidget(
      MuiTestApp(
        home: Center(
          child: MMenuButton<int?>(
            entries: [
              MMenuEntry(
                value: null,
                label: 'Clear',
                onSelected: () => leafCalls++,
              ),
            ],
            onSelected: selections.add,
            child: const Text('Menu'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Clear')),
      isSemantics(label: 'Clear', isButton: true, hasTapAction: true),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(selections, isEmpty);
    expect(leafCalls, 0);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(selections, isEmpty);
    expect(leafCalls, 1);
  });

  testWidgets('disabled menu item keeps its role and skips activation', (
    tester,
  ) async {
    await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
    var disabledCalls = 0;
    final result = MMenu.show<int>(
      anchorContext: tester.element(find.text('Anchor')),
      selected: 2,
      entries: [
        const MMenuEntry(value: 1, label: 'First'),
        MMenuEntry(
          value: 2,
          label: 'Unavailable',
          enabled: false,
          onSelected: () => disabledCalls++,
        ),
        const MMenuEntry(value: 3, label: 'Last'),
      ],
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Unavailable')),
      isSemantics(
        label: 'Unavailable',
        role: .menuItem,
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
        isFocusable: false,
      ),
    );
    expect(
      tester.getSemantics(find.text('First')),
      isSemantics(role: .menuItem, isEnabled: true, hasTapAction: true),
    );
    await tester.tapAt(tester.getCenter(find.text('Unavailable')));
    await tester.pumpAndSettle();
    expect(find.text('Unavailable'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(await result, 3);
    expect(disabledCalls, 0);
  });

  testWidgets('submenu action can open a route after both menus close', (
    tester,
  ) async {
    await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
    final anchor = tester.element(find.text('Anchor'));
    final events = <String>[];
    var anchorWasCurrent = false;
    late Future<bool?> alertResult;
    final result = MMenu.showAt<int>(
      anchor,
      const Offset(20, 20),
      entries: [
        MMenuEntry(
          value: 1,
          label: 'More',
          onSelected: () => events.add('parent'),
          submenu: [
            MMenuEntry(
              value: 2,
              label: 'Open',
              onSelected: () {
                events.add('leaf');
                anchorWasCurrent = ModalRoute.of(anchor)!.isCurrent;
                alertResult = MAlert.show<bool>(
                  anchor,
                  title: 'Continue?',
                  actions: const [MAction(label: 'Confirm', value: true)],
                );
              },
            ),
          ],
        ),
      ],
    ).then((value) => events.add('returned $value'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(events, isEmpty);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(events, ['leaf', 'returned 2']);
    expect(anchorWasCurrent, isTrue);
    await result;
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(await alertResult, isTrue);
    expect(ModalRoute.of(anchor)!.isCurrent, isTrue);
  });

  group('menu opened with the mouse', () {
    Future<BuildContext> openSubmenu(
      WidgetTester tester,
      TestGesture mouse,
    ) async {
      await mouse.moveTo(tester.getCenter(find.text('More')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      return tester.element(find.text('Child'));
    }

    Future<(TestGesture, List<int?>)> open(
      WidgetTester tester, {
      Offset location = const Offset(700, 500),
    }) async {
      final results = <int?>[];
      await tester.pumpWidget(
        MuiTestApp(
          builder: (_, child) => MInputScope(child: child!),
          home: Align(
            alignment: Alignment.topLeft,
            child: MMenuButton<int?>(
              entries: const [
                MMenuEntry(value: 1, label: 'First'),
                MMenuEntry(
                  value: 2,
                  label: 'More',
                  submenu: [MMenuEntry(value: 3, label: 'Child')],
                ),
                MMenuEntry(value: 4, label: 'Last'),
              ],
              onSelected: results.add,
              child: const Text('Menu'),
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: .mouse);
      await mouse.addPointer(location: location);
      addTearDown(mouse.removePointer);
      await mouse.down(tester.getCenter(find.text('Menu')));
      await mouse.up();
      await tester.pumpAndSettle();
      return (mouse, results);
    }

    testWidgets('starts with no active row', (tester) async {
      final (_, results) = await open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(results, [1]);
      expect(find.text('First'), findsNothing);
    });

    testWidgets('arrow up starts from the last row', (tester) async {
      final (_, results) = await open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(results, [4]);
    });

    testWidgets('escape keeps the submenu closed under a resting pointer', (
      tester,
    ) async {
      final (mouse, _) = await open(tester);
      await mouse.moveTo(tester.getCenter(find.text('More')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Child'), findsNothing);
      expect(find.text('First'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);
    });

    testWidgets('resting on another row closes the submenu', (tester) async {
      final (mouse, results) = await open(tester);
      await mouse.moveTo(tester.getCenter(find.text('More')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      await mouse.moveTo(tester.getCenter(find.text('Last')));
      await tester.pump(const Duration(milliseconds: 50));
      await mouse.moveTo(tester.getCenter(find.text('Child')));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Child'), findsOneWidget);
      await mouse.moveTo(tester.getCenter(find.text('Last')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      await mouse.down(tester.getCenter(find.text('Last')));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(results, [4]);
    });

    testWidgets('a click on empty space closes every level', (tester) async {
      final (mouse, results) = await open(tester);
      await openSubmenu(tester, mouse);
      await mouse.down(const Offset(700, 500));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      expect(find.text('First'), findsNothing);
      expect(results, isEmpty);
    });

    testWidgets('a click reaches the rows beside an open submenu', (
      tester,
    ) async {
      final (mouse, results) = await open(tester);
      await openSubmenu(tester, mouse);
      await mouse.down(tester.getCenter(find.text('More')));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
      await mouse.down(tester.getCenter(find.text('Last')));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(results, [4]);
      expect(find.text('First'), findsNothing);
    });

    testWidgets('a highlighted row fades in without darkening past its color', (
      tester,
    ) async {
      final (mouse, _) = await open(tester);
      await mouse.moveTo(tester.getCenter(find.text('More')));
      final target = tester.element(find.text('More')).theme.colors.selected;
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final box = tester
            .widgetList<DecoratedBox>(
              find.ancestor(
                of: find.text('More'),
                matching: find.byType(DecoratedBox),
              ),
            )
            .map((box) => box.decoration)
            .whereType<BoxDecoration>()
            .first;
        final color = box.color;
        if (color == null) continue;
        expect(color.withValues(alpha: 1), isSameColorAs(target));
      }
      await tester.pumpAndSettle();
    });

    testWidgets('resting on another row leaves a newer route alone', (
      tester,
    ) async {
      final (mouse, _) = await open(tester);
      final child = await openSubmenu(tester, mouse);
      await mouse.moveTo(tester.getCenter(find.text('Last')));
      await tester.pump(const Duration(milliseconds: 50));
      final alert = MAlert.notice(child, title: 'Notice');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Notice'), findsOneWidget);
      expect(find.text('Child'), findsOneWidget);
      Navigator.of(child).pop();
      await tester.pumpAndSettle();
      await alert;
      expect(find.text('Child'), findsOneWidget);
    });

    testWidgets('a submenu covers the rows behind it', (tester) async {
      tester.view.physicalSize = const Size(240, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final (mouse, _) = await open(tester, location: const Offset(200, 500));
      await openSubmenu(tester, mouse);
      final last = tester.getRect(find.text('Last'));
      final panel = tester.getRect(
        find
            .ancestor(of: find.text('Child'), matching: find.byType(MenuPanel))
            .first,
      );
      final overlap = last.intersect(panel);
      expect(overlap.width > 0 && overlap.height > 0, isTrue);
      await mouse.moveTo(overlap.center);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
    });
  });

  testWidgets('long dropdown reveals autofocus, wrapped focus and typeahead', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 180);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
    final result = MMenu.show<int>(
      anchorContext: tester.element(find.text('Anchor')),
      entries: [
        for (var index = 0; index < 40; index++)
          MMenuEntry(value: index, label: 'Row $index'),
        const MMenuEntry(value: 40, label: 'Zebra'),
      ],
      selected: 40,
    );
    Future<void> expectVisibleFocus(String label) async {
      await tester.pumpAndSettle();
      final target = find.text(label).hitTestable();
      expect(target, findsOneWidget);
      expect(Focus.of(tester.element(target)).hasPrimaryFocus, isTrue);
    }

    await expectVisibleFocus('Zebra');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await expectVisibleFocus('Row 0');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ, character: 'z');
    await expectVisibleFocus('Zebra');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(await result, 40);
  });

  for (final (left, top, expected) in [
    (264.0, 180.0, const Rect.fromLTWH(220, 226, 168, 56)),
    (32.0, 760.0, const Rect.fromLTWH(32, 698, 168, 56)),
  ]) {
    testWidgets('touch menu placement for anchor at ($left, $top)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          home: Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: 80,
                height: 40,
                child: MMenuButton<int>(
                  entries: const [MMenuEntry(value: 1, label: 'One')],
                  onSelected: (_) {},
                  child: const Text('Menu'),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      final surface = find.ancestor(
        of: find.text('One'),
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.getRect(surface), expected);
    });
  }

  for (final pointer in [true, false]) {
    testWidgets(
      'menu shortcut with pointer=$pointer',
      (tester) async {
        int? selected;
        await tester.pumpWidget(
          MuiTestApp(
            density: pointer
                ? const MuiDensity.pointer()
                : const MuiDensity.touch(),
            home: Center(
              child: MMenuButton<int>(
                entries: [
                  MMenuEntry(
                    value: 1,
                    label: 'Search all documents across every collection and folder',
                    shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
                  ),
                  const MMenuEntry(value: 2, label: 'Search all documents'),
                ],
                onSelected: (value) => selected = value,
                child: const Text('Menu'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Menu'));
        await tester.pumpAndSettle();
        final shortcut = find.text(
          defaultTargetPlatform == TargetPlatform.macOS ? '⌘K' : 'Ctrl+K',
        );
        final row = find
            .ancestor(of: shortcut, matching: find.byType(Row))
            .first;
        expect(tester.getTopRight(shortcut).dx, tester.getTopRight(row).dx);
        final label = find.text(
          'Search all documents across every collection and folder',
        );
        expect(tester.getSize(row).width, greaterThan(260));
        expect(
          tester.getTopLeft(shortcut).dx - tester.getTopRight(label).dx,
          closeTo(12, 0.01),
        );
        final plainRow = find
            .ancestor(
              of: find.text('Search all documents'),
              matching: find.byType(Row),
            )
            .first;
        expect(tester.widget<Row>(plainRow).children, hasLength(1));
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(selected, 1);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );
  }
}
