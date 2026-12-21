import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _groupHost({
  String? title,
  MuiDensity density = const MuiDensity.touch(),
  bool showLeadingIcons = false,
  required List<Widget> children,
}) => MuiTestApp(
  density: density,
  home: MScaffold(
    body: CustomScrollView(
      slivers: [
        MSliverSettingGroup(
          title: title,
          showLeadingIcons: showLeadingIcons,
          children: children,
        ),
      ],
    ),
  ),
);

void main() {
  group('MSliverSettingGroup', () {
    testWidgets('renders grouped rows, n-1 dividers, and optional title', (
      tester,
    ) async {
      await tester.pumpWidget(
        _groupHost(
          children: [
            for (var i = 0; i < 3; i++)
              MListTile(title: 'item$i', onTap: () {}),
          ],
        ),
      );
      expect(find.byType(MListTile), findsNWidgets(3));
      expect(find.byType(MListDivider), findsNWidgets(2));
      expect(find.byType(MListHeader), findsNothing);

      await tester.pumpWidget(
        _groupHost(
          title: 'Display',
          children: [MListTile(title: 'Theme', onTap: () {})],
        ),
      );
      expect(find.byType(MListHeader), findsOneWidget);
      expect(find.text('Display'), findsOneWidget);
    });

    testWidgets(
      'pointer density insets row dividers and omits Icon leadings unless opted in',
      (tester) async {
        const swatchKey = ValueKey('swatch');
        List<Widget> rows() => [
          MListTile(
            leading: const Icon(LucideIcons.palette),
            title: 'Accent',
            onTap: () {},
          ),
          MListTile(
            leading: const SizedBox(key: swatchKey, width: 20, height: 20),
            title: 'Mood',
            onTap: () {},
          ),
        ];

        await tester.pumpWidget(
          _groupHost(
            title: 'Appearance',
            density: const MuiDensity.pointer(),
            children: rows(),
          ),
        );
        expect(find.byType(MListDivider), findsOneWidget);
        final divider = tester.widget<MDivider>(
          find.descendant(
            of: find.byType(MListDivider),
            matching: find.byType(MDivider),
          ),
        );
        expect((divider.indent, divider.endIndent), (8.0, 8.0));
        expect(find.byIcon(LucideIcons.palette), findsNothing);
        expect(find.byKey(swatchKey), findsOneWidget);

        await tester.pumpWidget(
          _groupHost(
            title: 'Appearance',
            density: const MuiDensity.pointer(),
            showLeadingIcons: true,
            children: rows(),
          ),
        );
        expect(find.byIcon(LucideIcons.palette), findsOneWidget);
      },
    );
  });

  group('MSliverReorderableSettingGroup', () {
    late List<(int, int)> calls;
    setUp(() => calls = []);

    Future<void> pumpReorderable(
      WidgetTester tester, {
      bool reorderable = true,
    }) {
      tester.view.gestureSettings = const ui.GestureSettings(
        physicalTouchSlop: 8,
      );
      addTearDown(tester.view.resetGestureSettings);
      var items = ['a', 'b', 'c'];
      return tester.pumpWidget(
        MuiTestApp(
          locale: const Locale('zh'),
          home: MScaffold(
            body: StatefulBuilder(
              builder: (_, setState) => CustomScrollView(
                slivers: [
                  MSliverReorderableSettingGroup<String>(
                    items: items,
                    reorderable: reorderable,
                    onReorder: (from, to) => setState(() {
                      calls.add((from, to));
                      final next = [...items];
                      next.insert(to, next.removeAt(from));
                      items = next;
                    }),
                    itemBuilder: (_, item, handle) =>
                        MListTile(title: item, trailing: handle),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 2000)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Future<TestGesture> grabHandle(WidgetTester tester, int index) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(LucideIcons.gripVertical).at(index)),
      );
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(const Offset(0, 4));
        await tester.pump();
      }
      return gesture;
    }

    List<String> order(WidgetTester tester) => ['a', 'b', 'c']
      ..sort(
        (x, y) => tester
            .getTopLeft(find.text(x))
            .dy
            .compareTo(tester.getTopLeft(find.text(y)).dy),
      );

    testWidgets(
      'handle drag commits new index and dropping in place is a no-op',
      (tester) async {
        await pumpReorderable(tester);

        final drop = await grabHandle(tester, 1);
        await drop.moveBy(const Offset(0, -24));
        await tester.pump();
        await drop.up();
        await tester.pumpAndSettle();
        expect(calls, isEmpty);

        final move = await grabHandle(tester, 0);
        await move.moveBy(const Offset(0, 120));
        await tester.pump();
        await move.up();
        await tester.pumpAndSettle();
        expect(calls, [(0, 2)]);
        expect(order(tester), ['b', 'c', 'a']);
      },
    );

    testWidgets('long-pressing a row reorders items', (tester) async {
      await pumpReorderable(tester);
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

    testWidgets('Alt+arrow keys and semantics actions reorder items', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await pumpReorderable(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();
        expect(calls, [(0, 1), (1, 0)]);

        final node = tester.getSemantics(find.text('a'));
        final down = CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: '下移'),
        );
        expect(node.getSemanticsData().customSemanticsActionIds, [down]);
        node.owner!.performAction(node.id, SemanticsAction.customAction, down);
        await tester.pumpAndSettle();
        expect(order(tester), ['b', 'a', 'c']);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
      'disabling reorderable blocks drag and preserves stateful rows',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final inits = <String, int>{};
          final reorderable = ValueNotifier<bool>(true);
          addTearDown(reorderable.dispose);

          await tester.pumpWidget(
            MuiTestApp(
              home: MScaffold(
                body: ValueListenableBuilder<bool>(
                  valueListenable: reorderable,
                  builder: (_, canReorder, _) => CustomScrollView(
                    slivers: [
                      MSliverReorderableSettingGroup<String>(
                        items: const ['a', 'b', 'c'],
                        reorderable: canReorder,
                        onReorder: (from, to) => calls.add((from, to)),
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

          reorderable.value = false;
          await tester.pump();
          expect(inits, {'a': 1, 'b': 1, 'c': 1});
          expect(
            tester
                .getSemantics(find.text('a'))
                .getSemanticsData()
                .customSemanticsActionIds,
            anyOf(isNull, isEmpty),
          );
          final gesture = await grabHandle(tester, 0);
          await gesture.moveBy(const Offset(0, 120));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(calls, isEmpty);

          reorderable.value = true;
          await tester.pump();
          expect(inits, {'a': 1, 'b': 1, 'c': 1});
        } finally {
          semantics.dispose();
        }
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
