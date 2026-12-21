import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

enum _Range { week, month, year }

Future<void> _pump(
  WidgetTester tester, {
  required _Range selected,
  ValueChanged<_Range>? onChanged,
}) => tester.pumpWidget(
  MuiTestApp(
    home: MScaffold(
      body: MSegmentedControl<_Range>(
        selected: selected,
        onChanged: onChanged,
        options: const [
          MSegmentOption(value: .week, label: 'Week'),
          MSegmentOption(value: .month, label: 'Month'),
          MSegmentOption(value: .year, label: 'Year'),
        ],
      ),
    ),
  ),
);

void main() {
  group('MSegmentedControl', () {
    testWidgets(
      'dark pointer thumb has a single brighter pixel outside the fill',
      (tester) async {
        const key = ValueKey('track');
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            brightness: .dark,
            home: Center(
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: MColors.black,
                  child: SizedBox(
                    width: 200,
                    child: MSegmentedControl<int>(
                      selected: 0,
                      onChanged: (_) {},
                      options: const [
                        MSegmentOption(value: 0, label: 'A'),
                        MSegmentOption(value: 1, label: 'B'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(key),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          addTearDown(image.dispose);
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          int gray(int x, int y) => bytes.getUint8((image.width * y + x) * 4);
          expect(gray(50, 0), gray(150, 0));
          expect(gray(50, 1), greaterThan(gray(50, 2)));
          expect(gray(50, 2), greaterThan(gray(150, 2)));
          expect(gray(50, 2), gray(50, 3));
        });
      },
    );
    for (final (density, inset, track) in const [
      (MuiDensity.pointer(), 12.0, 2.0),
      (MuiDensity.touch(), 16.0, 4.0),
    ]) {
      testWidgets(
        'intrinsic and stretched segments pad equally at ${density.mode}',
        (tester) async {
          final control = MSegmentedControl<int>(
            selected: 0,
            onChanged: (_) {},
            options: const [
              MSegmentOption(value: 0, label: 'A'),
              MSegmentOption(value: 1, label: 'Long'),
            ],
          );
          for (final parent in [
            Row(children: [control]),
            FittedBox(fit: .scaleDown, child: control),
            SizedBox(width: 400, child: control),
          ]) {
            await tester.pumpWidget(
              MuiTestApp(
                density: density,
                home: Center(child: parent),
              ),
            );
            final segments = find.byType(MSegment);
            final first = tester.getRect(segments.first);
            final last = tester.getRect(segments.last);
            final label = tester.getRect(find.text('Long'));
            expect(first.width, closeTo(last.width, .01));
            expect(last.center.dx, closeTo(label.center.dx, .01));
            final width = parent is SizedBox
                ? 400.0
                : 2 * (track + label.width + 2 * inset);
            expect(
              tester.getSize(find.byType(MSegmentGroup)).width,
              closeTo(width, .01),
            );
            expect(label.left - last.left, greaterThanOrEqualTo(inset - .01));
          }
        },
      );
    }
    testWidgets(
      'a compact touch control uses spare padding before shrinking labels',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.touch(),
            home: Center(
              child: SizedBox(
                width: 132,
                child: MSegmentedControl<int>(
                  height: 32,
                  selected: 0,
                  onChanged: (_) {},
                  options: const [
                    MSegmentOption(value: 0, label: 'A'),
                    MSegmentOption(value: 1, label: 'AB'),
                    MSegmentOption(value: 2, label: 'C'),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(
          tester.getRect(find.text('AB')).height,
          tester.getRect(find.text('A')).height,
        );
      },
    );

    testWidgets('selects on tap and semantics tap, and disables when null', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        _Range? picked;
        await _pump(tester, selected: .month, onChanged: (v) => picked = v);

        await tester.tap(find.text('Year'));
        expect(picked, _Range.year);

        tester.semantics.tap(find.semantics.byLabel('Week'));
        expect(picked, _Range.week);

        await _pump(tester, selected: .month);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Month')),
          matchesSemantics(
            label: 'Month',
            isButton: true,
            isSelected: true,
            hasSelectedState: true,
            hasEnabledState: true,
          ),
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets(
      'moves selection with arrows, Home, and End while ignoring Ctrl',
      (tester) async {
        var selection = 2;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, update) => MSegmentedControl<int>(
                    options: [
                      for (var n = 1; n <= 3; n++)
                        MSegmentOption(value: n, label: '$n'),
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
        expect(
          tester.getSemantics(find.bySemanticsLabel('2')),
          isSemantics(isFocused: true),
        );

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
      },
    );

    testWidgets('shrinks a label wider than its segment to fit', (
      tester,
    ) async {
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
  });

  group('MSegmentGroup', () {
    testWidgets(
      'multi-select group has one tab stop and toggles only focused item',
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

        Future<void> key(LogicalKeyboardKey k) async {
          await tester.sendKeyEvent(k);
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
  });
}
