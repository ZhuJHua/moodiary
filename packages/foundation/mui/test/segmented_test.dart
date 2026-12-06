import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

enum _Range { week, month, year }

Future<void> _pump(
  WidgetTester tester, {
  required _Range selected,
  ValueChanged<_Range>? onChanged,
}) {
  return tester.pumpWidget(
    MuiTestApp(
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
}
