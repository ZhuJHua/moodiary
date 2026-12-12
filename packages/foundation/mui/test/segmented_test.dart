import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

enum _Range { week, month, year }

Future<void> _pump(
  WidgetTester tester, {
  required _Range selected,
  Brightness brightness = Brightness.light,
  ValueChanged<_Range>? onChanged,
}) {
  return tester.pumpWidget(
    MuiTestApp(
      brightness: brightness,
      accent: MuiAccent.indigo,
      home: MScaffold(
        body: MSegmentedControl<_Range>(
          selected: selected,
          onChanged: onChanged,
          options: const [
            MSegmentOption(value: .week, label: '周'),
            MSegmentOption(value: .month, label: '月'),
            MSegmentOption(value: .year, label: '年'),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('点按未选中的分段回调它的值', (tester) async {
    _Range? picked;
    await _pump(tester, selected: .month, onChanged: (v) => picked = v);

    await tester.tap(find.text('年'));
    expect(picked, _Range.year);
  });

  testWidgets('选中态写进语义，onChanged 为 null 时整组禁用', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, selected: .month);

    expect(
      tester.getSemantics(find.bySemanticsLabel('月')),
      matchesSemantics(
        label: '月',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasEnabledState: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('周')),
      matchesSemantics(
        label: '周',
        isButton: true,
        hasSelectedState: true,
        hasEnabledState: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('读屏的点按动作会切换分段', (tester) async {
    final handle = tester.ensureSemantics();
    _Range? picked;
    await _pump(tester, selected: .month, onChanged: (v) => picked = v);

    expect(
      tester.getSemantics(find.bySemanticsLabel('年')),
      matchesSemantics(
        label: '年',
        isButton: true,
        hasSelectedState: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    tester.semantics.tap(find.semantics.byLabel('年'));
    expect(picked, _Range.year);
    handle.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness segmented track and indicator use the Radix fills',
      (tester) async {
        await _pump(
          tester,
          selected: .month,
          brightness: brightness,
          onChanged: (_) {},
        );
        final theme = tester.element(find.byType(MSegmentGroup)).theme;
        final track = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(MSegmentGroup),
                matching: find.byType(Container),
              )
              .first,
        );
        final thumb = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(AnimatedAlign),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect((track.decoration! as ShapeDecoration).color, theme.colors.fill);
        final indicator = thumb.decoration as ShapeDecoration;
        expect(indicator.color, theme.colors.thumb);
        expect(indicator.shadows, theme.elevations.low);
        expect(
          (indicator.shape as RoundedSuperellipseBorder).side,
          BorderSide.none,
        );
        expect(theme.elevations.low.single.color.a, theme.isDark ? 0.0 : 0.06);
        final week = find.ancestor(
          of: find.text('周'),
          matching: find.byType(MSegment),
        );
        final mouse = await tester.createGesture(kind: .mouse);
        await mouse.addPointer(location: tester.getCenter(week));
        await tester.pumpAndSettle();
        expect(week, paints..rect(color: theme.colors.fillTint));
        await mouse.moveTo(tester.getCenter(find.text('年')));
        await tester.pumpAndSettle();
        expect(week, isNot(paints..rect(color: theme.colors.fillTint)));
        await mouse.removePointer();
        await _pump(tester, selected: .month, brightness: brightness);
        await tester.pumpAndSettle();
        final disabled =
            tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: find.byType(AnimatedAlign),
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .decoration
                as ShapeDecoration;
        expect(disabled.color, theme.colors.fill);
        expect(disabled.shadows, isNull);
      },
    );
  }

  testWidgets('the thumb slides to the picked segment', (tester) async {
    await _pump(tester, selected: .week, onChanged: (_) {});
    final thumb = find.descendant(
      of: find.byType(AnimatedAlign),
      matching: find.byType(DecoratedBox),
    );
    final colors = tester.element(thumb).theme.colors;
    void under(String label) => expect(
      tester.getRect(thumb).center.dx,
      closeTo(tester.getRect(find.text(label)).center.dx, 1),
    );
    under('周');
    expect(tester.widget<Text>(find.text('周')).style!.color, colors.text);
    expect(tester.widget<Text>(find.text('年')).style!.color, colors.textMuted);
    await _pump(tester, selected: .year, onChanged: (_) {});
    await tester.pumpAndSettle();
    under('年');
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('年')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<ColoredBox>(
            find.descendant(
              of: find.ancestor(
                of: find.text('年'),
                matching: find.byType(MInkWell),
              ),
              matching: find.byType(ColoredBox),
            ),
          )
          .map((box) => box.color.a),
      everyElement(0),
    );
    await mouse.removePointer();
    await _pump(tester, selected: .month);
    await tester.pumpAndSettle();
    under('月');
  });

  testWidgets('a label wider than its segment shrinks to fit', (tester) async {
    await tester.pumpWidget(
      MuiTestApp(
        home: MScaffold(
          body: Center(
            child: SizedBox(
              width: 120,
              child: MSegmentedControl<int>(
                selected: 0,
                onChanged: (_) {},
                options: const [
                  MSegmentOption(value: 0, label: 'Follow system'),
                  MSegmentOption(value: 1, label: 'On'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final label = tester.getRect(find.text('Follow system'));
    expect(label.width, lessThanOrEqualTo(60));
    expect(label.height, lessThan(tester.getRect(find.text('On')).height));
  });

  for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
    testWidgets('${density.mode} segment corners share a center', (
      tester,
    ) async {
      for (final height in <double?>[null, 44]) {
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: MScaffold(
              body: Center(
                child: MSegmentGroup(
                  height: height,
                  children: [
                    MSegment(
                      selected: true,
                      onTap: () {},
                      semanticLabel: 'Mon',
                      child: const Text('Mon'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final boxes = tester
            .widgetList<Container>(
              find.descendant(
                of: find.byType(MSegmentGroup),
                matching: find.byType(Container),
              ),
            )
            .toList();
        final outer = MuiRadius.forHeight(height ?? density.controlMd);
        expect(
          ((boxes.first.decoration! as ShapeDecoration).shape
                  as RoundedSuperellipseBorder)
              .borderRadius,
          BorderRadius.circular(outer),
        );
        final segment = tester.widget<MInkWell>(
          find.descendant(
            of: find.byType(MSegment),
            matching: find.byType(MInkWell),
          ),
        );
        expect(
          segment.borderRadius,
          BorderRadius.circular(outer - (density.mode == .pointer ? 2 : 4)),
        );
        final label = tester.element(find.text('Mon'));
        expect(segment.backgroundColor, label.theme.colors.selected);
        expect(DefaultTextStyle.of(label).style.color, label.theme.colors.text);
      }
    });
  }

  testWidgets(
    'weekday group has one tab stop and toggles only the focused day',
    (tester) async {
      final days = {1, 3, 5};
      final after = FocusNode();
      addTearDown(after.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: Center(
              child: Column(
                children: [
                  StatefulBuilder(
                    builder: (context, update) => MSegmentGroup(
                      height: 32,
                      children: [
                        for (var day = 1; day <= 7; day++)
                          MSegment(
                            selected: days.contains(day),
                            semanticLabel: '$day',
                            onTap: () => update(() {
                              if (!days.remove(day)) days.add(day);
                            }),
                            child: Text('$day'),
                          ),
                      ],
                    ),
                  ),
                  MInkWell(
                    focusNode: after,
                    onTap: () {},
                    child: const Text('After'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      Future<void> key(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }

      await key(LogicalKeyboardKey.tab);
      await key(LogicalKeyboardKey.arrowRight);
      await key(LogicalKeyboardKey.arrowRight);
      expect(days, {1, 3, 5});
      await key(LogicalKeyboardKey.space);
      expect(days, {1, 5});
      await key(LogicalKeyboardKey.end);
      await key(LogicalKeyboardKey.space);
      expect(days, {1, 5, 7});
      await key(LogicalKeyboardKey.home);
      await key(LogicalKeyboardKey.space);
      expect(days, {5, 7});
      await key(LogicalKeyboardKey.tab);
      expect(after.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('single selection follows keyboard focus', (tester) async {
    var selection = 2;
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MScaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, update) => MSegmentedControl<int>(
                options: [
                  for (var number = 1; number <= 3; number++)
                    MSegmentOption(value: number, label: '$number'),
                ],
                selected: selection,
                onChanged: (value) => update(() => selection = value),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(selection, 2);
    for (final (key, expected) in [
      (LogicalKeyboardKey.arrowLeft, 1),
      (LogicalKeyboardKey.end, 3),
      (LogicalKeyboardKey.home, 1),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(selection, expected);
    }
  });

  testWidgets(
    'MSegmentGroup with null height renders inside Column and ListView and shrinks focus nodes safely',
    (tester) async {
      final count = ValueNotifier<int>(3);
      addTearDown(count.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: ListView(
              children: [
                Column(
                  children: [
                    ValueListenableBuilder<int>(
                      valueListenable: count,
                      builder: (_, n, _) => MSegmentGroup(
                        children: [
                          for (var i = 0; i < n; i++)
                            MSegment(
                              selected: i == 0,
                              onTap: () {},
                              semanticLabel: 'Tab $i',
                              child: Text('Tab $i'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Tab 2'), findsOneWidget);

      // Focus the last segment and then shrink count so its FocusNode is removed.
      tester
          .widgetList<MInkWell>(find.byType(MInkWell))
          .last
          .focusNode!
          .requestFocus();
      await tester.pump();
      count.value = 1;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Tab 0'), findsOneWidget);
      expect(find.text('Tab 2'), findsNothing);
    },
  );
}
