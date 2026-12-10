import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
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

  testWidgets('outlined button attenuates the supplied Radix ink', (
    tester,
  ) async {
    final ink = radixBlue.light.alpha[10];
    await _pump(
      tester,
      const MuiDensity.touch(),
      MButton(
        label: 'Edit',
        variant: .outlined,
        foregroundColor: ink,
        onPressed: () {},
      ),
    );
    final target = find.descendant(
      of: find.byType(MButton),
      matching: find.byType(MInkWell),
    );
    final button = tester.widget<MInkWell>(target);
    final states = tester.element(target).theme.states;
    expect(
      button.overlayColor,
      ink.withValues(alpha: ink.a * states.pressedOpacity),
    );
    expect(
      (button.shape! as RoundedRectangleBorder).side.color,
      ink.withValues(alpha: ink.a * .5),
    );
  });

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
    expect(
      find.byType(MSlider),
      paints
        ..rrect(color: radixGray.light.solid[8])
        ..rrect(color: radixGray.light.alpha[2]),
    );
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
    expect(
      find.byType(MSeekLine),
      paints..rrect(color: radixGray.light.alpha[2]),
    );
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
        SizedBox(
          height: 56,
          child: MButton(label: 'Save', onPressed: () => calls++),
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
  testWidgets('pointer horizontal circle group uses compact metrics', (
    tester,
  ) async {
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
    final plusElement = tester.element(find.byIcon(LucideIcons.plus));
    expect(IconTheme.of(plusElement).size, 16);
    expect(
      IconTheme.of(plusElement).color,
      plusElement.theme.disabledForeground,
    );
  });
  for (final density in [
    const MuiDensity.touch(),
    const MuiDensity.pointer(),
  ]) {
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
      for (final tone in MIconButtonTone.values)
        (
          MIconButton(
            icon: const Icon(LucideIcons.plus),
            tone: tone,
            onPressed: null,
          ),
          tone != .plain,
        ),
      for (final tone in MCircleButtonTone.values)
        (MCircleButton(icon: const Icon(LucideIcons.plus), tone: tone), true),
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

  for (final brightness in Brightness.values) {
    testWidgets(
      'neutral filled button reacts to hover and press in $brightness',
      (tester) async {
        final theme = buildMuiTheme(brightness: brightness);
        await tester.pumpWidget(
          MuiTestApp(
            theme: theme,
            home: Center(
              child: MButton(label: 'Action', onPressed: () {}),
            ),
          ),
        );
        final button = find.byType(MButton);
        final surface = find.descendant(
          of: button,
          matching: find.byType(DecoratedBox),
        );
        Color? fill() =>
            (tester.widget<DecoratedBox>(surface).decoration as ShapeDecoration)
                .color;
        final idle = fill();
        expect(idle, theme.colors.accent);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(1, 1));
        await mouse.moveTo(tester.getCenter(button));
        await tester.pumpAndSettle();
        expect(fill(), theme.colors.accentHover);
        expect(fill(), isNot(idle));
        await mouse.removePointer();
        await tester.pumpAndSettle();
        expect(fill(), idle);

        final touch = await tester.startGesture(tester.getCenter(button));
        await tester.pumpAndSettle();
        expect(fill(), theme.colors.accentHover);
        expect(fill(), isNot(idle));
        await touch.up();
        await tester.pumpAndSettle();
        expect(fill(), idle);
      },
    );
  }
}
