import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _pump(WidgetTester tester, MuiDensity density, Widget child) =>
    tester.pumpWidget(
      MuiTestApp(
        density: density,
        home: MScaffold(body: Center(child: child)),
      ),
    );

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness select mark: off is a hairline ring', (
      tester,
    ) async {
      Future<BoxDecoration> pump(bool selected) async {
        await tester.pumpWidget(
          MuiTestApp(
            brightness: brightness,
            home: Center(
              child: SizedBox.square(
                dimension: 22,
                child: MSelectMark(selected: selected),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester
                .widget<AnimatedContainer>(find.byType(AnimatedContainer))
                .decoration!
            as BoxDecoration;
      }

      final colors = buildMuiTheme(brightness: brightness).colors;
      final off = await pump(false);
      expect(off.color, isNull);
      expect((off.border! as Border).top.color, colors.divider);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final contrasted = await pump(false);
      expect((contrasted.border! as Border).top.color, colors.border);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      final on = await pump(true);
      expect(on.color, colors.accent);
      expect((on.border! as Border).top.color, colors.accent);
    });
  }

  testWidgets(
    'media button owns short and long presses across its touch target',
    (tester) async {
      final events = <String>[];
      await _pump(
        tester,
        const MuiDensity.touch(),
        GestureDetector(
          onLongPress: () => events.add('parent'),
          child: MIconButton(
            tone: .overlay,
            diameter: 36,
            onPressed: () => events.add('tap'),
            onLongPress: () => events.add('hold'),
            icon: const Icon(LucideIcons.info),
          ),
        ),
      );
      final button = find.byType(MIconButton);
      await tester.tap(button);
      await tester.longPress(button);
      await tester.longPressAt(tester.getTopLeft(button) + const Offset(2, 2));
      expect(events, ['tap', 'hold', 'hold']);
      final element = tester.element(find.byIcon(LucideIcons.info));
      expect(IconTheme.of(element).color, element.theme.colors.onMedia);
    },
  );

  testWidgets('slider steps, clamps and announces formatted values', (
    tester,
  ) async {
    var value = 2.0;
    final ends = <double>[];
    await _pump(
      tester,
      const MuiDensity.pointer(),
      StatefulBuilder(
        builder: (context, setState) => MSlider(
          min: 1,
          max: 4,
          divisions: 3,
          value: value,
          label: '$value',
          semanticFormatter: (value) => '${value.toInt()} days',
          onChanged: (next) => setState(() => value = next),
          onChangeEnd: ends.add,
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    final node = find.semantics
        .byPredicate((node) => node.value == '4 days')
        .evaluate()
        .single;
    expect(node.value, '4 days');
    node.owner!.performAction(node.id, SemanticsAction.decrease);
    await tester.pump();
    expect(ends, [3, 1, 4, 3]);
  });

  testWidgets(
    'drag shows the current slider label and commits once on release',
    (tester) async {
      var value = 0.0;
      final starts = <double>[], ends = <double>[];
      await _pump(
        tester,
        const MuiDensity.touch(),
        SizedBox(
          width: 200,
          child: StatefulBuilder(
            builder: (context, setState) => MSlider(
              value: value,
              divisions: 4,
              label: 'Level $value',
              onChangeStart: starts.add,
              onChanged: (next) => setState(() => value = next),
              onChangeEnd: ends.add,
            ),
          ),
        ),
      );
      final slider = find.byType(MSlider);
      expect(tester.getSize(slider).height, greaterThanOrEqualTo(44));
      double labelOpacity() => tester
          .widget<AnimatedOpacity>(
            find.ancestor(
              of: find.textContaining('Level'),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
      expect(labelOpacity(), 0);
      final gesture = await tester.startGesture(
        tester.getCenter(slider) - const Offset(90, 0),
      );
      await gesture.moveBy(const Offset(40, 0));
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      expect(find.text('Level 0.5'), findsOneWidget);
      expect(labelOpacity(), 1);
      expect(starts, [0]);
      expect(ends, isEmpty);
      await gesture.up();
      await tester.pump();
      expect(ends, [0.5]);
      expect(labelOpacity(), 0);
    },
  );

  testWidgets('tick labels sit under their divisions inside the slider', (
    tester,
  ) async {
    var value = 1.0;
    await _pump(
      tester,
      const MuiDensity.touch(),
      SizedBox(
        width: 300,
        child: StatefulBuilder(
          builder: (context, setState) => MSlider(
            value: value,
            min: 1,
            max: 16,
            divisions: 15,
            tickLabel: (index) => const {0: '1', 7: '8', 15: '16'}[index],
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    final slider = tester.getRect(find.byType(MSlider));
    for (final label in ['1', '8', '16']) {
      final rect = tester.getRect(find.text(label));
      expect(rect.left, greaterThanOrEqualTo(slider.left));
      expect(rect.right, lessThanOrEqualTo(slider.right));
    }
    await tester.tapAt(tester.getCenter(find.text('8')));
    await tester.pumpAndSettle();
    expect(value, 8);
  });

  testWidgets('seek line shows its time only while pressed', (tester) async {
    Future<double> opacity(bool pressed) async {
      await _pump(
        tester,
        const MuiDensity.touch(),
        SizedBox(
          width: 200,
          child: MSeekLine(value: .5, pressed: pressed, label: '1:17'),
        ),
      );
      await tester.pumpAndSettle();
      return tester
          .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity;
    }

    expect(await opacity(false), 0);
    expect(await opacity(true), 1);
  });

  testWidgets('compact slider leaves gestures and semantics to its parent', (
    tester,
  ) async {
    var taps = 0;
    await _pump(
      tester,
      const MuiDensity.touch(),
      Semantics(
        label: 'Playback',
        child: GestureDetector(
          onTap: () => taps++,
          behavior: HitTestBehavior.opaque,
          child: const MSlider.compact(value: 0.5),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(MSlider)));
    expect(taps, 1);
    final node = tester.getSemantics(find.bySemanticsLabel('Playback'));
    expect(node.childrenCount, 0);
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.increase),
      isFalse,
    );
  });

  testWidgets('radio row selects once and participates in group navigation', (
    tester,
  ) async {
    final changes = <int?>[];
    var selected = 1;
    await _pump(
      tester,
      const MuiDensity.pointer(),
      StatefulBuilder(
        builder: (context, setState) => RadioGroup<int>(
          groupValue: selected,
          onChanged: (next) {
            changes.add(next);
            setState(() => selected = next!);
          },
          child: Column(
            children: [
              for (final value in [1, 2])
                MListTile.radio(value: value, title: 'Option $value'),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Option 2')),
      isSemantics(
        label: 'Option 2',
        hasCheckedState: true,
        isInMutuallyExclusiveGroup: true,
        isButton: false,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('Option 2'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(changes, [2, 1]);
  });

  testWidgets('touch small button also responds outside its painted surface', (
    tester,
  ) async {
    var calls = 0;
    await _pump(
      tester,
      const MuiDensity.touch(),
      MButton(label: 'Save', size: .sm, onPressed: () => calls++),
    );
    final hit = tester.getRect(find.byType(MButton));
    expect(hit.height, 48);
    await tester.tapAt(hit.topCenter + const Offset(0, 2));
    expect(calls, 1);
    await _pump(
      tester,
      const MuiDensity.touch(),
      SizedBox(
        width: 160,
        height: 56,
        child: MButton(label: 'Save', size: .sm, onPressed: () {}),
      ),
    );
    final ink = find.byType(MInkWell);
    expect(tester.getSize(ink), const Size(160, 56));
    expect(
      (tester.widget<MInkWell>(ink).shape! as RoundedRectangleBorder)
          .borderRadius,
      BorderRadius.circular(6),
    );
  });
  testWidgets(
    'a stretched pointer button keeps its design radius and keyboard ring',
    (tester) async {
      var calls = 0;
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MInputScope(
          child: SizedBox(
            height: 56,
            child: MButton(label: 'Save', onPressed: () => calls++),
          ),
        ),
      );
      final ink = find.byType(MInkWell);
      expect(tester.getSize(ink).height, 56);
      expect(
        (tester.widget<MInkWell>(ink).shape! as RoundedRectangleBorder)
            .borderRadius,
        BorderRadius.circular(6),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final ring = find.byType(CompositedTransformFollower);
      expect(ring, findsOneWidget);
      expect(tester.getSize(ring).height, 64);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, 1);
    },
  );
  testWidgets('pointer field clear follows hover and focus without growing', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'Diary');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    final field = MField(controller: controller, focusNode: focus);
    await _pump(tester, const MuiDensity.pointer(), field);
    final input = find.byType(MField);
    final clear = find.byIcon(LucideIcons.x);
    expect(tester.getSize(input).height, 32);
    expect(clear, findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(input));
    await tester.pump();
    expect(clear, findsOneWidget);
    expect(tester.getSize(input).height, 32);
    focus.requestFocus();
    await tester.pump();
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(clear, findsOneWidget);
    focus.unfocus();
    await tester.pumpAndSettle();
    expect(clear, findsNothing);
    await mouse.removePointer();
    await _pump(tester, const MuiDensity.touch(), field);
    await tester.pumpAndSettle();
    expect(clear, findsOneWidget);
    expect(tester.getSize(input).height, 48);
  });
  testWidgets(
    'macOS paints a centered 32 px pointer field and lays out a 48 px touch field',
    (tester) async {
      final controller = TextEditingController(text: 'Diary');
      addTearDown(controller.dispose);
      for (final error in [null, 'Required']) {
        await _pump(
          tester,
          const MuiDensity.pointer(),
          MField(controller: controller, errorText: error),
        );
        await tester.pumpAndSettle();
        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        final fill = tester.renderObject<RenderBox>(
          find.byType(TextSelectionGestureDetector),
        );
        final line = editable.renderEditable;
        expect(fill.size.height, 32);
        expect(
          line.localToGlobal(line.size.center(Offset.zero)).dy,
          closeTo(fill.localToGlobal(fill.size.center(Offset.zero)).dy, 0.5),
        );
      }
      await _pump(
        tester,
        const MuiDensity.touch(),
        MField(controller: controller),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MField)).height, 48);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
  testWidgets('pointer chips and horizontal circle group use compact metrics', (
    tester,
  ) async {
    for (final size in MChipSize.values) {
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MChip(label: 'Tag', size: size),
      );
      expect(
        tester.getSize(find.byType(MChip)).height,
        size == .small ? 24 : 28,
      );
      final label = tester.element(find.text('Tag'));
      expect(DefaultTextStyle.of(label).style.fontSize, 12);
      expect(
        tester.getTopLeft(find.text('Tag')).dx -
            tester.getTopLeft(find.byType(MChip)).dx,
        8,
      );
    }
    await _pump(
      tester,
      const MuiDensity.pointer(),
      const MCircleButtonGroup(
        axis: Axis.horizontal,
        items: [
          MCircleButtonItem(icon: Icon(LucideIcons.plus), tooltip: 'Add'),
          MCircleButtonItem(icon: Icon(LucideIcons.x), tooltip: 'Cancel'),
        ],
      ),
    );
    expect(tester.getSize(find.byType(MCircleButtonGroup)), const Size(89, 44));
    expect(
      IconTheme.of(tester.element(find.byIcon(LucideIcons.plus))).size,
      16,
    );
  });
  for (final density in [
    const MuiDensity.touch(),
    const MuiDensity.pointer(),
  ]) {
    testWidgets('${density.mode} field paints its error outline', (
      tester,
    ) async {
      await _pump(tester, density, const MField(errorText: 'Required'));
      final field = find.byType(MField);
      final theme = tester.element(field).theme;
      final fill = tester.widget<DecoratedBox>(
        find.descendant(
          of: field,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).color ==
                    theme.colors.fillStronger,
          ),
        ),
      );
      final decoration = fill.decoration as BoxDecoration;
      expect(
        decoration.borderRadius,
        BorderRadius.circular(density.mode == .pointer ? 6 : 8),
      );
      expect(
        decoration.border,
        Border.all(
          color: theme.colors.danger.border,
          width: theme.borders.thin,
        ),
      );
    });
    testWidgets('${density.mode} segment corners share a center', (
      tester,
    ) async {
      for (final height in <double?>[null, 44]) {
        await _pump(
          tester,
          density,
          MSegmentGroup(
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
          (boxes.first.decoration! as BoxDecoration).borderRadius,
          BorderRadius.circular(outer),
        );
        expect(
          (boxes.last.decoration! as BoxDecoration).borderRadius,
          BorderRadius.circular(outer - (density.mode == .pointer ? 2 : 4)),
        );
      }
    });
    testWidgets('${density.mode} buttons use their design height and radius', (
      tester,
    ) async {
      for (final size in MButtonSize.values) {
        for (final variant in MButtonVariant.values) {
          var calls = 0;
          await _pump(
            tester,
            density,
            MButton(
              label: 'Save',
              icon: const Icon(LucideIcons.plus),
              onPressed: () => calls++,
              variant: variant,
              size: size,
            ),
          );
          final ink = find.byType(MInkWell);
          final shape =
              tester.widget<MInkWell>(ink).shape! as RoundedRectangleBorder;
          final height = size.heightFor(density);
          expect(tester.getSize(ink).height, height);
          expect(
            shape.borderRadius,
            BorderRadius.circular(MuiRadius.forHeight(height)),
          );
          await tester.tap(find.text('Save'));
          expect(calls, 1);
        }
      }
    });
    testWidgets('${density.mode} icon buttons honor size, shape and tooltip', (
      tester,
    ) async {
      for (final size in MIconButtonSize.values) {
        for (final shape in MIconButtonShape.values) {
          await _pump(
            tester,
            density,
            MIconButton(
              icon: const Icon(LucideIcons.plus),
              onPressed: () {},
              tooltip: 'Add',
              shortcut: const SingleActivator(LogicalKeyboardKey.keyA),
              size: size,
              shape: shape,
            ),
          );
          final ink = find.byType(MInkWell);
          final height = size == .sm ? density.controlSm : density.controlMd;
          expect(tester.getSize(ink), Size.square(height));
          final outline = tester.widget<MInkWell>(ink).shape;
          if (shape == .circle) {
            expect(outline, isA<CircleBorder>());
          } else {
            expect(
              (outline! as RoundedRectangleBorder).borderRadius,
              BorderRadius.circular(MuiRadius.forHeight(height)),
            );
          }
          expect(
            IconTheme.of(tester.element(find.byIcon(LucideIcons.plus))).size,
            density.icon,
          );
          expect(tester.widget<MTooltip>(find.byType(MTooltip)).message, 'Add');
        }
      }
    });
  }
  testWidgets('busy and disabled buttons ignore activation', (tester) async {
    var calls = 0;
    for (final busy in [true, false]) {
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MButton(
          label: 'Save',
          busy: busy,
          onPressed: busy ? () => calls++ : null,
        ),
      );
      expect(find.byType(MSpinner), busy ? findsOneWidget : findsNothing);
      await tester.tap(find.text('Save'));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, 0);
    }
  });

  testWidgets('only buttons with a container keep one while disabled', (
    tester,
  ) async {
    for (final (button, filled) in <(Widget, bool)>[
      for (final variant in MButtonVariant.values)
        (
          MButton(label: 'Save', variant: variant, onPressed: null),
          variant != .plain && variant != .danger,
        ),
      for (final tone in MCircleButtonTone.values)
        (
          MIconButton(
            icon: const Icon(LucideIcons.plus),
            tone: tone,
            onPressed: null,
          ),
          tone != .plain,
        ),
    ]) {
      await _pump(tester, const MuiDensity.touch(), button);
      await tester.pumpAndSettle();
      final decoration =
          tester
                  .widget<AnimatedContainer>(find.byType(AnimatedContainer))
                  .decoration!
              as ShapeDecoration;
      expect(decoration.color!.a > 0, filled, reason: '$button');
    }
  });

  testWidgets(
    'weekday group has one tab stop and toggles only the focused day',
    (tester) async {
      final days = {1, 3, 5};
      final after = FocusNode();
      addTearDown(after.dispose);
      await _pump(
        tester,
        const MuiDensity.pointer(),
        Column(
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
    await _pump(
      tester,
      const MuiDensity.pointer(),
      StatefulBuilder(
        builder: (context, update) => MSegmentedControl<int>(
          options: [
            for (var number = 1; number <= 3; number++)
              MSegmentOption(value: number, label: '$number'),
          ],
          selected: selection,
          onChanged: (value) => update(() => selection = value),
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
}
