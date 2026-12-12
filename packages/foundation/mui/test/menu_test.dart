import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/overlays/menu_panel.dart';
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
      tester.element(find.text('Anchor')),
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
      tester.element(find.text('Anchor')),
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

    testWidgets(
      'hover and keyboard highlight one row, with a gray open submenu trigger',
      (tester) async {
        final (mouse, _) = await open(tester);
        final colors = tester.element(find.text('More')).theme.colors;
        Color? background(String label) => tester
            .widget<MInkWell>(
              find
                  .ancestor(
                    of: find.text(label, skipOffstage: false),
                    matching: find.byType(MInkWell, skipOffstage: false),
                  )
                  .first,
            )
            .backgroundColor;
        await mouse.moveTo(tester.getCenter(find.text('First')));
        await tester.pumpAndSettle();
        expect(background('First'), colors.fillHover);
        expect(
          tester.widget<Text>(find.text('First')).style?.color,
          colors.text,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pumpAndSettle();
        expect(background('First'), MColors.transparent);
        expect(background('Last'), colors.fillHover);
        await mouse.moveTo(tester.getCenter(find.text('More')));
        await tester.pump();
        expect(background('More'), colors.fillHover);
        expect(background('Last'), MColors.transparent);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);
        expect(background('More'), colors.fill);
      },
    );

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
      final last = tester.getRect(
        find
            .ancestor(of: find.text('Last'), matching: find.byType(MInkWell))
            .first,
      );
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
      tester.element(find.text('Anchor')),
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
    (264.0, 180.0, const Rect.fromLTWH(192, 226, 196, 56)),
    (32.0, 760.0, const Rect.fromLTWH(32, 632, 196, 56)),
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
        await tester.tap(find.text('Menu'), kind: PointerDeviceKind.mouse);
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

  for (final contextMenu in [true, false]) {
    testWidgets(
      'destructive label, shortcut, icon and check follow the active row (context=$contextMenu)',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            accent: MuiAccent.blue,
            platform: TargetPlatform.windows,
            home: Text('Anchor'),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        final anchor = tester.element(find.text('Anchor'));
        const entries = [
          MMenuEntry(
            value: 2,
            label: 'Delete',
            icon: LucideIcons.trash2,
            isDestructive: true,
            shortcut: SingleActivator(LogicalKeyboardKey.delete),
          ),
          MMenuEntry(value: 1, label: 'Keep'),
        ];
        final result = contextMenu
            ? MMenu.showAt<int>(
                anchor,
                const Offset(10, 10),
                selected: 2,
                entries: entries,
              )
            : MMenu.show<int>(anchor, selected: 2, entries: entries);
        await tester.pumpAndSettle();
        final label = find.text('Delete').first;
        final colors = tester.element(label).theme.colors;
        final row = find
            .ancestor(of: label, matching: find.byType(MInkWell))
            .first;
        expect(
          tester.widget<MInkWell>(row).backgroundColor,
          colors.danger.subtle,
        );
        final labels = tester.widgetList<Text>(
          find.descendant(of: row, matching: find.byType(Text)),
        );
        expect(labels.map((text) => text.style?.color), [
          colors.danger.text,
          colors.textMuted,
        ]);
        expect(
          tester.widget<Icon>(find.byIcon(LucideIcons.trash2)).color,
          colors.danger.text,
        );
        expect(
          tester.widget<Icon>(find.byIcon(LucideIcons.check)).color,
          colors.accentText,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(label).style?.color, colors.danger.text);
        expect(
          tester.widget<Icon>(find.byIcon(LucideIcons.check)).color,
          colors.accentText,
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(label));
        await tester.pumpAndSettle();
        expect(
          tester.widget<MInkWell>(row).backgroundColor,
          colors.danger.subtle,
        );
        expect(
          tester.widget<Text>(find.text('Keep')).style?.color,
          colors.text,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await result, isNull);
      },
    );
  }

  group('keyboard navigation and modifier filtering', () {
    testWidgets('Home and End jump to first and last enabled items', (
      tester,
    ) async {
      await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
      final result = MMenu.show<int>(
        tester.element(find.text('Anchor')),
        selected: 2,
        entries: const [
          MMenuEntry(value: 0, label: 'Disabled Top', enabled: false),
          MMenuEntry(value: 1, label: 'First'),
          MMenuDivider(),
          MMenuEntry(value: 2, label: 'Middle'),
          MMenuEntry(value: 3, label: 'Last'),
          MMenuEntry(value: 4, label: 'Disabled Bottom', enabled: false),
        ],
      );
      await tester.pumpAndSettle();
      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

      expect(focused('Middle'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(focused('Last'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(focused('First'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, 1);
    });

    testWidgets('modifier combinations are ignored by type-ahead and arrows', (
      tester,
    ) async {
      await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
      final result = MMenu.show<int>(
        tester.element(find.text('Anchor')),
        selected: 2,
        entries: const [
          MMenuEntry(value: 1, label: 'Alpha'),
          MMenuEntry(value: 2, label: 'Beta'),
          MMenuEntry(value: 3, label: 'Gamma'),
        ],
      );
      await tester.pumpAndSettle();
      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;
      expect(focused('Beta'), isTrue);

      for (final modifier in [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.altLeft,
      ]) {
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
        expect(focused('Beta'), isTrue, reason: modifier.keyLabel);
      }

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG, character: 'G');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(focused('Gamma'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });

    testWidgets(
      'editor panel reveals the current row and keeps the scroll position on hover',
      (tester) async {
        final controller = MMenuPanelController();
        await tester.pumpWidget(
          MuiTestApp(
            accent: MuiAccent.blue,
            home: RawMenuAnchor(
              controller: controller,
              overlayBuilder: (_, _) => Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  height: 240,
                  child: MMenu.panel<int>(
                    controller: controller,
                    selected: 20,
                    entries: [
                      for (var i = 0; i < 40; i++)
                        MMenuEntry(value: i, label: 'Row $i'),
                    ],
                  ),
                ),
              ),
              child: Focus(
                autofocus: true,
                onKeyEvent: (_, event) => controller.handleKey(event),
                child: const Text('Editor'),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        final colors = tester.element(find.text('Editor')).theme.colors;
        void expectActive(int index) {
          final active = find.byWidgetPredicate(
            (widget) =>
                widget is MInkWell &&
                widget.backgroundColor == colors.fillHover,
          );
          expect(active, findsOneWidget);
          expect(
            find.descendant(of: active, matching: find.text('Row $index')),
            findsOneWidget,
          );
          expect(find.text('Row $index').hitTestable(), findsOneWidget);
          expect(
            Focus.of(tester.element(find.text('Editor'))).hasPrimaryFocus,
            isTrue,
          );
        }

        expectActive(20);
        final neighbor = find.text('Row 19');
        final position = tester.getCenter(neighbor);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer();
        addTearDown(mouse.removePointer);
        await mouse.moveTo(position);
        await tester.pumpAndSettle();
        expectActive(19);
        expect(tester.getCenter(neighbor), position);
        for (final (key, index) in [
          (LogicalKeyboardKey.end, 39),
          (LogicalKeyboardKey.home, 0),
        ]) {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expectActive(index);
        }
        controller.close();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'editor panel closes on Tab, navigates Home/End, and ignores modifiers',
      (tester) async {
        final controller = MMenuPanelController();
        int? chosen;
        await tester.pumpWidget(
          MuiTestApp(
            home: RawMenuAnchor(
              controller: controller,
              overlayBuilder: (_, _) => Align(
                alignment: Alignment.topLeft,
                child: MMenu.panel<int>(
                  controller: controller,
                  selected: 2,
                  entries: [
                    const MMenuEntry(
                      value: 0,
                      label: 'Disabled',
                      enabled: false,
                    ),
                    MMenuEntry(
                      value: 1,
                      label: 'First',
                      onSelected: () => chosen = 1,
                    ),
                    MMenuEntry(
                      value: 2,
                      label: 'Middle',
                      onSelected: () => chosen = 2,
                    ),
                    MMenuEntry(
                      value: 3,
                      label: 'Last',
                      onSelected: () => chosen = 3,
                    ),
                  ],
                ),
              ),
              child: Focus(
                autofocus: true,
                onKeyEvent: (_, event) => controller.handleKey(event),
                child: const Text('Editor'),
              ),
            ),
          ),
        );
        controller.open();
        await tester.pump();
        expect(controller.isOpen, isTrue);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(controller.isOpen, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(chosen, 1);
        expect(controller.isOpen, isFalse);

        controller.open();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(controller.isOpen, isFalse);
      },
    );
  });

  group('open-time shortcut visibility', () {
    List<MMenuEntry<int>> shortcutEntries() => [
      MMenuEntry(
        value: 1,
        label: 'Search',
        shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
      ),
      const MMenuEntry(value: 2, label: 'Settings'),
    ];

    testWidgets(
      'pure touch hides shortcuts and mid-open mouse/keyboard does not jump width',
      (tester) async {
        for (final density in const [
          MuiDensity.touch(),
          MuiDensity.pointer(),
        ]) {
          await tester.pumpWidget(
            MuiTestApp(
              density: density,
              platform: TargetPlatform.windows,
              home: Center(
                child: MMenuButton<int>(
                  entries: shortcutEntries(),
                  onSelected: (_) {},
                  child: const Text('Menu'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Menu'));
          await tester.pumpAndSettle();

          expect(find.text('Ctrl+K'), findsNothing);
          final panel = find.byType(MenuPanel);
          final initialWidth = tester.getSize(panel).width;

          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(
            location: tester.getCenter(find.text('Search')),
          );
          await mouse.moveBy(const Offset(2, 0));
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();

          expect(find.text('Ctrl+K'), findsNothing);
          expect(tester.getSize(panel).width, initialWidth);

          await mouse.removePointer();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'keyboard open shows shortcuts and mid-open touch does not jump width',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.touch(),
            platform: TargetPlatform.windows,
            home: Center(
              child: MMenuButton<int>(
                entries: shortcutEntries(),
                onSelected: (_) {},
                child: const Text('Menu'),
              ),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(find.text('Ctrl+K'), findsOneWidget);
        final panel = find.byType(MenuPanel);
        final initialWidth = tester.getSize(panel).width;

        final touch = await tester.startGesture(
          tester.getCenter(find.text('Search')),
          kind: PointerDeviceKind.touch,
        );
        await tester.pump();
        expect(find.text('Ctrl+K'), findsOneWidget);
        expect(tester.getSize(panel).width, initialWidth);
        await touch.cancel();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      },
    );

    testWidgets('context menu obeys live input and hides shortcuts on macOS', (
      tester,
    ) async {
      for (final (platform, expectedWithMouse) in const [
        (TargetPlatform.macOS, false),
        (TargetPlatform.windows, true),
      ]) {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: platform,
            home: const Center(child: Text('Anchor')),
          ),
        );
        final anchor = tester.element(find.text('Anchor'));
        final shortcutText = platform == TargetPlatform.macOS ? '⌘K' : 'Ctrl+K';

        // Pure touch context menu hides shortcuts on every platform.
        await tester.tap(find.text('Anchor'));
        final touchMenu = MMenu.showAt<int>(
          anchor,
          const Offset(100, 100),
          entries: shortcutEntries(),
        );
        await tester.pumpAndSettle();
        expect(find.text(shortcutText), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await touchMenu;

        // Mouse context menu shows shortcuts on Windows, hides on macOS.
        await tester.tap(find.text('Anchor'), kind: PointerDeviceKind.mouse);
        final mouseMenu = MMenu.showAt<int>(
          anchor,
          const Offset(100, 100),
          entries: shortcutEntries(),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(shortcutText),
          expectedWithMouse ? findsOneWidget : findsNothing,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await mouseMenu;
      }
    });
  });

  testWidgets(
    'context menu removes disabled groups and clamps to the overlay',
    (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          platform: TargetPlatform.macOS,
          home: MScaffold(body: Text('anchor')),
        ),
      );
      final anchor = tester.element(find.text('anchor'));
      const disabled = MMenuEntry(value: 0, label: 'Disabled', enabled: false);
      expect(
        await MMenu.showAt(
          anchor,
          Offset.zero,
          entries: [disabled, const MMenuDivider()],
        ),
        isNull,
      );
      final result = MMenu.showAt(
        anchor,
        const Offset(799, 599),
        entries: [
          disabled,
          const MMenuDivider(),
          const MMenuEntry(
            value: 1,
            label: 'Open',
            shortcut: SingleActivator(LogicalKeyboardKey.keyO, meta: true),
          ),
          const MMenuDivider(),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Disabled'), findsNothing);
      expect(find.byType(MDivider), findsNothing);
      expect(find.text('⌘O'), findsNothing);
      final item = tester.getRect(find.text('Open'));
      expect(item.right, lessThan(799));
      expect(item.bottom, lessThan(599));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, 1);
    },
  );

  testWidgets(
    'dropdown focuses selection and supports typeahead and submenu navigation',
    (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          platform: TargetPlatform.macOS,
          home: MScaffold(body: Text('anchor')),
        ),
      );
      final result = MMenu.show(
        tester.element(find.text('anchor')),
        selected: 2,
        entries: const [
          MMenuEntry(value: 1, label: 'Alpha'),
          MMenuEntry(value: 2, label: 'Beta'),
          MMenuEntry(
            value: 3,
            label: 'More',
            submenu: [MMenuEntry(value: 4, label: 'Child')],
          ),
        ],
      );
      await tester.pumpAndSettle();
      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;
      expect(focused('Beta'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
      await tester.pump();
      expect(focused('Alpha'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(focused('More'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(focused('Child'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(focused('More'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, 4);
    },
  );

  testWidgets('RTL submenu mirrors ArrowLeft to open and ArrowRight to close', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        platform: TargetPlatform.macOS,
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const MScaffold(body: Center(child: Text('anchor'))),
      ),
    );
    final result = MMenu.show<int>(
      tester.element(find.text('anchor')),
      entries: const [
        MMenuEntry(
          value: 1,
          label: 'More',
          submenu: [MMenuEntry(value: 2, label: 'Child')],
        ),
      ],
    );
    await tester.pumpAndSettle();
    bool focused(String label) =>
        Focus.of(tester.element(find.text(label))).hasPrimaryFocus;
    expect(focused('More'), isTrue);

    // ArrowRight does NOT open the submenu in RTL.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Child'), findsNothing);

    // ArrowLeft opens the submenu in RTL.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(focused('Child'), isTrue);

    // ArrowRight closes the submenu in RTL.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Child'), findsNothing);
    expect(focused('More'), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await result, isNull);
  });

  testWidgets(
    'MMenuHeader renders section captions, skips empty sections, and is skipped by arrows',
    (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: Center(child: Text('anchor')),
        ),
      );
      final result = MMenu.show<int>(
        tester.element(find.text('anchor')),
        entries: const [
          MMenuHeader('Empty Top'),
          MMenuDivider(),
          MMenuHeader('View'),
          MMenuEntry(value: 1, label: 'Timeline'),
          MMenuEntry(value: 2, label: 'Feed'),
          MMenuDivider(),
          MMenuHeader('Sort'),
          MMenuEntry(value: 3, label: 'Newest'),
          MMenuDivider(),
          MMenuHeader('Empty Bottom'),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text('Empty Top'), findsNothing);
      expect(find.text('Empty Bottom'), findsNothing);
      expect(find.text('View'), findsOneWidget);
      expect(find.text('Sort'), findsOneWidget);

      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

      expect(focused('Timeline'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(focused('Feed'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(focused('Newest'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, 3);
    },
  );

  testWidgets(
    'MMenu.showBuilder keeps menu open on closeOnSelect: false and rebuilds dynamic groups',
    (tester) async {
      var mode = 'timeline';
      var sort = 'newest';
      await tester.pumpWidget(
        const MuiTestApp(home: Center(child: Text('anchor'))),
      );

      final closed = MMenu.showBuilder<void>(
        tester.element(find.text('anchor')),
        alignEnd: true,
        builder: (context, rebuild) => [
          const MMenuHeader('View'),
          MMenuEntry<void>(
            value: null,
            label: 'Timeline',
            selected: mode == 'timeline',
            closeOnSelect: false,
            onSelected: () {
              mode = 'timeline';
              if (sort == 'edited') sort = 'newest';
              rebuild();
            },
          ),
          MMenuEntry<void>(
            value: null,
            label: 'Feed',
            selected: mode == 'feed',
            closeOnSelect: false,
            onSelected: () {
              mode = 'feed';
              rebuild();
            },
          ),
          const MMenuDivider(),
          const MMenuHeader('Sort'),
          MMenuEntry<void>(
            value: null,
            label: 'Newest',
            selected: sort == 'newest',
            closeOnSelect: false,
            onSelected: () {
              sort = 'newest';
              rebuild();
            },
          ),
          if (mode == 'feed')
            MMenuEntry<void>(
              value: null,
              label: 'Recently edited',
              selected: sort == 'edited',
              closeOnSelect: false,
              onSelected: () {
                sort = 'edited';
                rebuild();
              },
            ),
        ],
      );
      await tester.pumpAndSettle();

      // Two checkmarks (one per group), feed-only option hidden initially.
      expect(find.byIcon(LucideIcons.check), findsNWidgets(2));
      expect(find.text('Recently edited'), findsNothing);

      // Tapping Feed keeps menu open and appends dynamic option.
      await tester.tap(find.text('Feed'));
      await tester.pumpAndSettle();
      expect(mode, 'feed');
      expect(find.text('Recently edited'), findsOneWidget);
      expect(find.byIcon(LucideIcons.check), findsNWidgets(2));

      // Tapping dynamic option updates selection without dismissing.
      await tester.tap(find.text('Recently edited'));
      await tester.pumpAndSettle();
      expect(sort, 'edited');
      expect(find.text('Timeline'), findsOneWidget);

      // Switching back shrinks entries cleanly.
      await tester.tap(find.text('Timeline'));
      await tester.pumpAndSettle();
      expect(sort, 'newest');
      expect(find.text('Recently edited'), findsNothing);

      // Dismiss by tapping outside.
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text('Timeline'), findsNothing);
      await closed;
    },
  );

  testWidgets(
    'switching or rapidly reopening submenus during exit transition does not collide GlobalKeys',
    (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          platform: TargetPlatform.macOS,
          home: Center(child: Text('anchor')),
        ),
      );
      final closed = MMenu.show<int>(
        tester.element(find.text('anchor')),
        entries: const [
          MMenuEntry(
            value: 1,
            label: 'First',
            submenu: [MMenuEntry(value: 11, label: 'First child')],
          ),
          MMenuEntry(
            value: 2,
            label: 'Second',
            submenu: [MMenuEntry(value: 22, label: 'Second child')],
          ),
        ],
      );
      await tester.pumpAndSettle();

      // Open First submenu, close it, and immediately reopen within its exit transition.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('First child'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      expect(find.text('Second child'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await closed, 22);
    },
  );

  testWidgets(
    'MMenu.showBuilder defers node disposal and keeps keyboard focus when focused row shrinks or shifts to a header',
    (tester) async {
      var showExtra = true;
      var insertHeader = false;
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: Center(child: Text('anchor')),
        ),
      );

      final closed = MMenu.showBuilder<String>(
        tester.element(find.text('anchor')),
        builder: (context, rebuild) => [
          if (insertHeader) const MMenuHeader('Dynamic'),
          MMenuEntry(
            value: 'alpha',
            label: 'Alpha',
            closeOnSelect: false,
            onSelected: () {
              insertHeader = true;
              rebuild();
            },
          ),
          const MMenuEntry(value: 'beta', label: 'Beta'),
          if (showExtra)
            MMenuEntry(
              value: 'gamma',
              label: 'Gamma',
              closeOnSelect: false,
              onSelected: () {
                showExtra = false;
                rebuild();
              },
            ),
        ],
      );
      await tester.pumpAndSettle();

      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

      // Move to the last entry (Gamma) and shrink the list while it is focused.
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(focused('Gamma'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Gamma'), findsNothing);
      expect(focused('Beta'), isTrue);

      // Keyboard navigation still works after shrinking.
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(focused('Alpha'), isTrue);

      // Shift a header into index 0 (the currently focused slot).
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Dynamic'), findsOneWidget);
      expect(focused('Alpha'), isTrue);

      // Arrow keys and typeahead still work after header shift.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(focused('Beta'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await closed, isNull);
    },
  );

  testWidgets(
    'MMenu.showBuilder updates open submenu live and closes it if parent disappears',
    (tester) async {
      var pinned = false;
      var keepSubmenu = true;
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: Center(child: Text('anchor')),
        ),
      );

      final closed = MMenu.showBuilder<String>(
        tester.element(find.text('anchor')),
        builder: (context, rebuild) => [
          const MMenuEntry(value: 'root', label: 'Root'),
          if (keepSubmenu)
            MMenuEntry(
              value: 'more',
              label: 'More',
              submenu: [
                MMenuEntry(
                  value: 'pin',
                  label: pinned ? 'Pinned' : 'Unpinned',
                  selected: pinned,
                  closeOnSelect: false,
                  onSelected: () {
                    pinned = !pinned;
                    rebuild();
                  },
                ),
                MMenuEntry(
                  value: 'remove-parent',
                  label: 'Remove parent',
                  closeOnSelect: false,
                  onSelected: () {
                    keepSubmenu = false;
                    rebuild();
                  },
                ),
              ],
            ),
        ],
      );
      await tester.pumpAndSettle();

      // Open More submenu.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Unpinned'), findsOneWidget);
      expect(find.byIcon(LucideIcons.check), findsNothing);

      // Toggle closeOnSelect: false entry inside submenu -> updates live.
      await tester.tap(find.text('Unpinned'));
      await tester.pumpAndSettle();
      expect(find.text('Pinned'), findsOneWidget);
      expect(find.byIcon(LucideIcons.check), findsOneWidget);

      // Removing the submenu's parent entry closes the submenu cleanly.
      await tester.tap(find.text('Remove parent'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Pinned'), findsNothing);
      expect(find.text('More'), findsNothing);
      expect(find.text('Root'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await closed, isNull);
    },
  );

  testWidgets('submenu chevron mirrors in RTL directionality', (tester) async {
    for (final (direction, expectedIcon) in const [
      (TextDirection.ltr, LucideIcons.chevronRight),
      (TextDirection.rtl, LucideIcons.chevronLeft),
    ]) {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          builder: (_, child) =>
              Directionality(textDirection: direction, child: child!),
          home: const MScaffold(body: Center(child: Text('anchor'))),
        ),
      );
      final closed = MMenu.show<int>(
        tester.element(find.text('anchor')),
        entries: const [
          MMenuEntry(
            value: 1,
            label: 'More',
            submenu: [MMenuEntry(value: 2, label: 'Child')],
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(expectedIcon), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await closed;
    }
  });

  testWidgets(
    'MMenu.showBuilder keeps keyboard focus after shrinking from 4 entries to 1',
    (tester) async {
      var reduced = false;
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: Center(child: Text('anchor')),
        ),
      );
      final closed = MMenu.showBuilder<String>(
        tester.element(find.text('anchor')),
        builder: (context, rebuild) => [
          const MMenuEntry(value: 'only', label: 'Only'),
          if (!reduced) ...[
            const MMenuEntry(value: 'two', label: 'Two'),
            const MMenuEntry(value: 'three', label: 'Three'),
            MMenuEntry(
              value: 'four',
              label: 'Four',
              closeOnSelect: false,
              onSelected: () {
                reduced = true;
                rebuild();
              },
            ),
          ],
        ],
      );
      await tester.pumpAndSettle();

      // Move focus to the 4th entry (index 3) and shrink directly to 1 entry.
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Only'), findsOneWidget);
      expect(find.text('Four'), findsNothing);

      // The single remaining entry should now have focus and activate on Enter.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await closed, 'only');
    },
  );
}
