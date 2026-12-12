import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/shape.dart'
    show MSliverClipRSuperellipse;
import 'package:mui/testing.dart';

Widget _host({
  required int itemCount,
  String? title,
  double viewportHeight = 600,
  ScrollController? controller,
}) => MuiTestApp(
  home: MScaffold(
    body: SizedBox(
      height: viewportHeight,
      child: CustomScrollView(
        controller: controller,
        slivers: [
          MSliverSettingGroup(
            title: title,
            children: [
              for (var i = 0; i < itemCount; i++)
                MListTile(title: 'item$i', onTap: () {}),
            ],
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('n 项之间 n-1 条分隔线，首尾不画', (tester) async {
    await tester.pumpWidget(_host(itemCount: 3));
    expect(find.byType(MListTile), findsNWidgets(3));
    expect(find.byType(MListDivider), findsNWidgets(2));
    final clip = tester.widget<MSliverClipRSuperellipse>(
      find.byType(MSliverClipRSuperellipse),
    );
    final theme = tester.element(find.byType(MSliverSettingGroup)).theme;
    expect(clip.borderRadius, theme.containerBorderRadius(.group));
    expect(
      MuiRadius.of(tester.element(find.byType(MListTile).first)),
      theme.containerBorderRadius(.group),
    );
  });

  testWidgets('分隔线高一个设备像素，不占列表高度', (tester) async {
    await tester.pumpWidget(_host(itemCount: 2));
    final divider = find.byType(MDivider);
    final line = find.descendant(
      of: divider,
      matching: find.byType(ColoredBox),
    );
    expect(tester.getSize(line).height, 1 / tester.view.devicePixelRatio);
    expect(tester.getSize(divider).height, 0);
  });

  testWidgets('给了标题才有标题行', (tester) async {
    await tester.pumpWidget(_host(itemCount: 2));
    expect(find.byType(MListHeader), findsNothing);

    await tester.pumpWidget(_host(itemCount: 2, title: '显示'));
    expect(find.byType(MListHeader), findsOneWidget);
    expect(find.text('显示'), findsOneWidget);
  });

  group('pointer Proposal B setting groups', () {
    testWidgets(
      'MSliverSettingGroup renders cardless with hairline header divider, 8px rail, and omits Icon leading unless showLeadingIcons is true',
      (tester) async {
        const swatchKey = ValueKey('swatch');
        Widget buildGroup({bool showLeadingIcons = false}) => MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: CustomScrollView(
              slivers: [
                MSliverSettingGroup(
                  title: 'Appearance',
                  showLeadingIcons: showLeadingIcons,
                  children: [
                    MListTile(
                      leading: const Icon(LucideIcons.palette),
                      title: 'Accent',
                      onTap: () {},
                    ),
                    MListTile(
                      leading: const SizedBox(
                        key: swatchKey,
                        width: 20,
                        height: 20,
                      ),
                      title: 'Mood',
                      onTap: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        await tester.pumpWidget(buildGroup());

        // Cardless: no outer clip, card fill, or row-to-row MListDivider.
        expect(find.byType(MSliverClipRSuperellipse), findsNothing);
        expect(find.byType(DecoratedSliver), findsNothing);
        expect(find.byType(MListDivider), findsNothing);

        // Single hairline header divider aligned to 8px rail.
        expect(find.byType(MListHeader), findsOneWidget);
        final divider = tester.widget<MDivider>(find.byType(MDivider));
        expect(divider.space, 0);
        expect(divider.indent, 8);
        expect(divider.endIndent, 8);

        // Header title, divider line, and row text all align at x = 8.
        final groupLeft = tester.getTopLeft(find.byType(CustomScrollView)).dx;
        expect(tester.getTopLeft(find.text('Appearance')).dx - groupLeft, 8);
        expect(tester.getTopLeft(find.text('Accent')).dx - groupLeft, 8);

        // Icon leading omitted; custom non-Icon leading preserved.
        expect(find.byIcon(LucideIcons.palette), findsNothing);
        expect(find.byKey(swatchKey), findsOneWidget);

        // Opt-in showLeadingIcons keeps Icon leading visible.
        await tester.pumpWidget(buildGroup(showLeadingIcons: true));
        expect(find.byIcon(LucideIcons.palette), findsOneWidget);
        expect(find.byKey(swatchKey), findsOneWidget);
      },
    );

    testWidgets(
      'MListGroup renders cardless in pointer density and respects showLeadingIcons',
      (tester) async {
        const avatarKey = ValueKey('avatar');
        Widget buildGroup({bool showLeadingIcons = false}) => MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: MListGroup(
              showLeadingIcons: showLeadingIcons,
              children: [
                MListTile(
                  leading: const Icon(LucideIcons.moon),
                  title: 'Theme',
                  onTap: () {},
                ),
                MListTile(
                  leading: const SizedBox(
                    key: avatarKey,
                    width: 24,
                    height: 24,
                  ),
                  title: 'Profile',
                  onTap: () {},
                ),
              ],
            ),
          ),
        );

        await tester.pumpWidget(buildGroup());
        expect(find.byType(MListDivider), findsNothing);
        expect(find.byIcon(LucideIcons.moon), findsNothing);
        expect(find.byKey(avatarKey), findsOneWidget);

        await tester.pumpWidget(buildGroup(showLeadingIcons: true));
        expect(find.byIcon(LucideIcons.moon), findsOneWidget);
      },
    );

    testWidgets(
      'touch MSliverSettingGroup keeps fillSubtle card, MListDivider, and Icon leading',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.touch(),
            home: MScaffold(
              body: CustomScrollView(
                slivers: [
                  MSliverSettingGroup(
                    title: 'Appearance',
                    children: [
                      MListTile(
                        leading: const Icon(LucideIcons.palette),
                        title: 'Accent',
                        onTap: () {},
                      ),
                      MListTile(
                        leading: const Icon(LucideIcons.moon),
                        title: 'Theme',
                        onTap: () {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(MSliverClipRSuperellipse), findsOneWidget);
        expect(find.byType(DecoratedSliver), findsOneWidget);
        final decorated = tester.widget<DecoratedSliver>(
          find.byType(DecoratedSliver),
        );
        final theme = tester.element(find.byType(MSliverSettingGroup)).theme;
        expect(
          (decorated.decoration as BoxDecoration).color,
          theme.colors.fillSubtle,
        );
        expect(find.byType(MListDivider), findsOneWidget);
        expect(find.byIcon(LucideIcons.palette), findsOneWidget);
        expect(find.byIcon(LucideIcons.moon), findsOneWidget);
      },
    );

    testWidgets(
      'pointer switchTile inside setting group stays quiet on hover while retaining row tap',
      (tester) async {
        var enabled = false;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: StatefulBuilder(
                builder: (context, setState) => MListGroup(
                  children: [
                    MListTile.switchTile(
                      leading: const Icon(LucideIcons.bell),
                      title: 'Notifications',
                      value: enabled,
                      onChanged: (next) => setState(() => enabled = next),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.byIcon(LucideIcons.bell), findsNothing);
        final ink = tester.widget<MInkWell>(
          find.ancestor(
            of: find.text('Notifications'),
            matching: find.byType(MInkWell),
          ),
        );
        expect(ink.hoverColor, MColors.transparent);
        expect(ink.pressedColor, MColors.transparent);

        await tester.tap(find.text('Notifications'));
        await tester.pumpAndSettle();
        expect(enabled, isTrue);
      },
    );

    testWidgets(
      'pointer MSliverReorderableSettingGroup is cardless with header divider and keeps leading Icons',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: CustomScrollView(
                slivers: [
                  MSliverReorderableSettingGroup<String>(
                    title: 'Toolbar',
                    items: const ['Bold', 'Italic'],
                    onReorder: (_, _) {},
                    itemBuilder: (_, item, handle) => MListTile(
                      leading: Icon(
                        item == 'Bold' ? LucideIcons.bold : LucideIcons.italic,
                      ),
                      title: item,
                      trailing: handle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(MListDivider), findsNothing);
        final divider = tester.widget<MDivider>(find.byType(MDivider));
        expect(divider.space, 0);
        expect(divider.indent, 8);
        expect(divider.endIndent, 8);
        expect(find.byIcon(LucideIcons.bold), findsOneWidget);
        expect(find.byIcon(LucideIcons.italic), findsOneWidget);
      },
    );
  });

  group('可排序的组', () {
    final calls = <(int, int)>[];
    setUp(calls.clear);

    // 页面可滚动且设备 slop 小于 kTouchSlop，手柄才真要和滚动抢手势
    Future<void> pumpHost(WidgetTester tester, {bool reorderable = true}) {
      tester.view.gestureSettings = const ui.GestureSettings(
        physicalTouchSlop: 8,
      );
      addTearDown(tester.view.resetGestureSettings);
      return tester.pumpWidget(
        _ReorderHost(const ['a', 'b', 'c'], calls, reorderable: reorderable),
      );
    }

    // 真实触摸是一串小步 move，滚动的设备 slop 会先到
    Future<TestGesture> grabHandle(WidgetTester tester, int i) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(LucideIcons.gripVertical).at(i)),
      );
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(const Offset(0, 4));
        await tester.pump();
      }
      return gesture;
    }

    int visibleDividers(WidgetTester tester) => tester
        .widgetList<AnimatedOpacity>(
          find.ancestor(
            of: find.byType(MListDivider),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .where((o) => o.opacity == 1)
        .length;

    List<String> order(WidgetTester tester) => ['a', 'b', 'c']
      ..sort(
        (x, y) => tester
            .getTopLeft(find.text(x))
            .dy
            .compareTo(tester.getTopLeft(find.text(y)).dy),
      );

    testWidgets('只在相邻行之间画分隔线', (tester) async {
      await pumpHost(tester);
      expect(find.byType(MListTile), findsNWidgets(3));
      expect(visibleDividers(tester), 2);
    });

    testWidgets('拖手柄：落位动画结束才回调，to 按移除后的下标', (tester) async {
      await pumpHost(tester);
      final gesture = await grabHandle(tester, 0);
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls, isEmpty);
      await tester.pumpAndSettle();
      expect(calls, [(0, 2)]);
      expect(order(tester), ['b', 'c', 'a']);
    });

    testWidgets('长按整行也能拖', (tester) async {
      await pumpHost(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(MListTile).at(2)),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(0, -160));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, [(2, 0)]);
      expect(order(tester), ['c', 'a', 'b']);
    });

    testWidgets('拖动中洞口两侧的分隔线隐藏，放下后恢复', (tester) async {
      await pumpHost(tester);
      final gesture = await grabHandle(tester, 1);
      await tester.pumpAndSettle();
      expect(visibleDividers(tester), 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(visibleDividers(tester), 2);
    });

    testWidgets('放回原位不回调', (tester) async {
      await pumpHost(tester);
      final gesture = await grabHandle(tester, 1);
      await gesture.moveBy(const Offset(0, -24));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(order(tester), ['a', 'b', 'c']);
    });

    testWidgets('无障碍：上移/下移', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpHost(tester);
      final node = tester.getSemantics(find.text('a'));
      final down = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: '下移'),
      );
      expect(node.getSemanticsData().customSemanticsActionIds, [down]);
      node.owner!.performAction(node.id, SemanticsAction.customAction, down);
      await tester.pumpAndSettle();
      expect(calls, [(0, 1)]);
      expect(order(tester), ['b', 'a', 'c']);
      semantics.dispose();
    });

    testWidgets('关掉 reorderable：手柄、长按、无障碍动作都不排序', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpHost(tester, reorderable: false);
      final gesture = await grabHandle(tester, 0);
      await gesture.moveBy(const Offset(0, 120));
      await gesture.up();
      await tester.pumpAndSettle();

      final press = await tester.startGesture(
        tester.getCenter(find.byType(MListTile).at(2)),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await press.moveBy(const Offset(0, -160));
      await press.up();
      await tester.pumpAndSettle();

      expect(calls, isEmpty);
      expect(order(tester), ['a', 'b', 'c']);
      expect(
        tester
            .getSemantics(find.text('a'))
            .getSemanticsData()
            .customSemanticsActionIds,
        anyOf(isNull, isEmpty),
      );
      semantics.dispose();
    });

    testWidgets('触摸密度下同样支持 Alt+方向键排序且手柄常显', (tester) async {
      await pumpHost(tester);
      expect(
        find.byIcon(LucideIcons.gripVertical).hitTestable(),
        findsNWidgets(3),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(calls, [(0, 1)]);
      expect(order(tester), ['b', 'a', 'c']);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(calls, [(0, 1), (1, 0)]);
      expect(order(tester), ['a', 'b', 'c']);
    });

    testWidgets('键盘聚焦无子焦点行时绘制焦点环，触摸点击后隐藏', (tester) async {
      await pumpHost(tester);
      RoundedSuperellipseBorder focusRingOf(String label) {
        final box = tester.widget<DecoratedBox>(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is DecoratedBox &&
                      w.position == DecorationPosition.foreground,
                ),
              )
              .first,
        );
        return (box.decoration as ShapeDecoration).shape
            as RoundedSuperellipseBorder;
      }

      final theme = tester.element(find.text('a')).theme;
      expect(focusRingOf('a').side, BorderSide.none);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        focusRingOf('a'),
        RoundedSuperellipseBorder(
          borderRadius: theme.containerBorderRadius(.group),
          side: BorderSide(
            color: theme.colors.focus,
            width: theme.borders.focusRing,
          ),
        ),
      );

      await tester.tap(find.text('a'));
      await tester.pump();
      expect(focusRingOf('a').side, BorderSide.none);
    });

    testWidgets(
      'pointer reorder handles appear on hover and unfurnished rows support Alt+arrows',
      (tester) async {
        final items = ['First', 'Second', 'Third'];
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: TargetPlatform.macOS,
            home: MScaffold(
              body: StatefulBuilder(
                builder: (context, setState) => CustomScrollView(
                  slivers: [
                    MSliverReorderableSettingGroup<String>(
                      items: List.of(items),
                      itemBuilder: (_, item, handle) =>
                          MListTile(title: item, trailing: handle),
                      onReorder: (from, to) => setState(
                        () => items.insert(to, items.removeAt(from)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(
          find.byIcon(LucideIcons.gripVertical).hitTestable(),
          findsNothing,
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(790, 590));
        await mouse.moveTo(tester.getCenter(find.text('Second')));
        await tester.pumpAndSettle();
        expect(
          find.byIcon(LucideIcons.gripVertical).hitTestable(),
          findsOneWidget,
        );
        await mouse.removePointer();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(items, ['Second', 'First', 'Third']);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();
        expect(items, ['First', 'Second', 'Third']);
      },
    );

    testWidgets(
      'moving a row across first/last/interior edges preserves child state',
      (tester) async {
        final inits = <String, int>{};
        final items = ValueNotifier<List<String>>(['a', 'b', 'c']);
        addTearDown(items.dispose);
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.touch(),
            home: MScaffold(
              body: ValueListenableBuilder<List<String>>(
                valueListenable: items,
                builder: (_, list, _) => CustomScrollView(
                  slivers: [
                    MSliverReorderableSettingGroup<String>(
                      items: list,
                      onReorder: (_, _) {},
                      itemBuilder: (_, item, handle) => _StatefulRowProbe(
                        id: item,
                        onInit: () => inits[item] = (inits[item] ?? 0) + 1,
                        trailing: handle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(inits, {'a': 1, 'b': 1, 'c': 1});
        // Move 'a' (first) -> interior, 'b' (interior) -> first.
        items.value = ['b', 'a', 'c'];
        await tester.pump();
        expect(inits, {'a': 1, 'b': 1, 'c': 1});
      },
    );

    testWidgets(
      'changing items or disabling reorderable during pending long-press does not crash',
      (tester) async {
        final items = ValueNotifier<List<String>>(['a', 'b', 'c']);
        final reorderable = ValueNotifier<bool>(true);
        addTearDown(items.dispose);
        addTearDown(reorderable.dispose);
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.touch(),
            home: MScaffold(
              body: ValueListenableBuilder<List<String>>(
                valueListenable: items,
                builder: (_, list, _) => ValueListenableBuilder<bool>(
                  valueListenable: reorderable,
                  builder: (_, canReorder, _) => CustomScrollView(
                    slivers: [
                      MSliverReorderableSettingGroup<String>(
                        items: list,
                        reorderable: canReorder,
                        onReorder: (from, to) => calls.add((from, to)),
                        itemBuilder: (_, item, handle) =>
                            MListTile(title: item, trailing: handle),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        // Pending long-press on last row, then shrink list before timeout.
        final g1 = await tester.startGesture(tester.getCenter(find.text('c')));
        await tester.pump(kLongPressTimeout ~/ 2);
        items.value = ['a'];
        await tester.pump();
        await tester.pump(kLongPressTimeout);
        await g1.moveBy(const Offset(0, -80));
        await g1.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(calls, isEmpty);

        // Restore list, pending long-press on row 0, then disable reorderable.
        items.value = ['a', 'b', 'c'];
        await tester.pump();
        final g2 = await tester.startGesture(tester.getCenter(find.text('a')));
        await tester.pump(kLongPressTimeout ~/ 2);
        reorderable.value = false;
        await tester.pump();
        await tester.pump(kLongPressTimeout);
        await g2.moveBy(const Offset(0, 120));
        await g2.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(calls, isEmpty);
      },
    );

    testWidgets(
      'second pointer during pending long-press does not overwrite first pointer target',
      (tester) async {
        await pumpHost(tester);
        final first = await tester.startGesture(
          tester.getCenter(find.byType(MListTile).at(0)),
        );
        await tester.pump(kLongPressTimeout ~/ 2);
        final second = await tester.startGesture(
          tester.getCenter(find.byType(MListTile).at(2)),
        );
        // First pointer's long-press completes first.
        await tester.pump(kLongPressTimeout);
        await first.moveBy(const Offset(0, 140));
        await tester.pump();
        await first.up();
        await second.up();
        await tester.pumpAndSettle();
        expect(calls, [(0, 2)]);
      },
    );
  });
}

class _StatefulRowProbe extends StatefulWidget {
  const _StatefulRowProbe({
    required this.id,
    required this.onInit,
    required this.trailing,
  });

  final String id;
  final VoidCallback onInit;
  final Widget trailing;

  @override
  State<_StatefulRowProbe> createState() => _StatefulRowProbeState();
}

class _StatefulRowProbeState extends State<_StatefulRowProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) =>
      MListTile(title: widget.id, trailing: widget.trailing);
}

class _ReorderHost extends StatefulWidget {
  final List<String> initial;
  final List<(int, int)> calls;
  final bool reorderable;

  const _ReorderHost(this.initial, this.calls, {this.reorderable = true});

  @override
  State<_ReorderHost> createState() => _ReorderHostState();
}

class _ReorderHostState extends State<_ReorderHost> {
  late var _items = widget.initial;

  @override
  Widget build(BuildContext context) => MuiTestApp(
    locale: const Locale('zh'),
    home: MScaffold(
      body: CustomScrollView(
        slivers: [
          MSliverReorderableSettingGroup<String>(
            items: _items,
            reorderable: widget.reorderable,
            onReorder: (from, to) => setState(() {
              widget.calls.add((from, to));
              _items = [..._items];
              _items.insert(to, _items.removeAt(from));
            }),
            itemBuilder: (_, item, handle) =>
                MListTile(title: item, trailing: handle),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 2000)),
        ],
      ),
    ),
  );
}
