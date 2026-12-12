import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/testing.dart';

import 'support/contrast.dart';

Future<void> _pump(WidgetTester tester, MuiDensity density, Widget child) =>
    tester.pumpWidget(
      MuiTestApp(
        density: density,
        home: MScaffold(body: Center(child: child)),
      ),
    );

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness select mark uses a neutral edge and accent check',
      (tester) async {
        for (final highContrast in [false, true]) {
          final theme = buildMuiTheme(
            brightness: brightness,
            accent: MuiAccent.amber,
            contrastLevel: highContrast ? 1 : 0,
          );
          for (final selected in [false, true]) {
            await tester.pumpWidget(
              MuiTestApp(
                theme: theme,
                highContrast: highContrast,
                home: Center(child: MSelectMark(selected: selected)),
              ),
            );
            await tester.pumpAndSettle();
            final mark = tester.widget<AnimatedContainer>(
              find.descendant(
                of: find.byType(MSelectMark),
                matching: find.byType(AnimatedContainer),
              ),
            );
            final decoration = mark.decoration! as BoxDecoration;
            final check = find.byIcon(LucideIcons.check);
            if (selected) {
              expect(decoration.color, theme.colors.accent);
              expect(decoration.border, isNull);
              expect(tester.widget<Icon>(check).color, theme.colors.onAccent);
            } else {
              expect(decoration.color, isNull);
              expect(decoration.border, Border.all(color: theme.colors.border));
              expect(check, findsNothing);
            }
          }
        }
      },
    );
  }

  testWidgets('unselected media mark contrasts with white and black photos', (
    tester,
  ) async {
    for (final photo in [MColors.white, MColors.black]) {
      await tester.pumpWidget(
        MuiTestApp(
          home: ColoredBox(
            color: photo,
            child: const Center(
              child: MSelectMark(selected: false, onMedia: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mark = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(MSelectMark),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final decoration = mark.decoration! as BoxDecoration;
      final fill = Color.alphaBlend(decoration.color!, photo);
      final ring = Color.alphaBlend(
        (decoration.border! as Border).top.color,
        fill,
      );
      double ratio(Color a, Color b) =>
          contrastRatio(a.toARGB32(), b.toARGB32());

      expect(ratio(ring, fill), greaterThanOrEqualTo(3));
      expect(
        ratio(photo == MColors.white ? fill : ring, photo),
        greaterThanOrEqualTo(3),
      );
    }
  });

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

  testWidgets(
    'media overlay buttons preserve their explicit fill and pressed overlay',
    (tester) async {
      const glyph = Icon(LucideIcons.play);
      for (final button in [
        MIconButton(icon: glyph, tone: .overlay, onPressed: () {}),
        MCircleButton(icon: glyph, tone: .overlay, onPressed: () {}),
      ]) {
        await _pump(tester, const MuiDensity.touch(), button);
        final target = find.byType(MInkWell);
        final ink = tester.widget<MInkWell>(target);
        final theme = tester.element(target).theme;
        final colors = theme.colors;
        final (fill, fg) = button is MIconButton
            ? (colors.scrim.withValues(alpha: .54), colors.onMedia)
            : (colors.overlay, colors.text);
        expect(
          (ink.child as DecoratedBox).decoration,
          isA<ShapeDecoration>().having((d) => d.color, 'fill', fill),
        );
        expect(
          ink.overlayColor,
          fg.withValues(alpha: theme.states.pressedOpacity),
        );
        expect(IconTheme.of(tester.element(find.byWidget(glyph))).color, fg);
      }
    },
  );

  testWidgets(
    'outlined button preserves its explicit foreground and border tint',
    (tester) async {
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
      expect(button.overlayColor, isNull);
      expect(
        DefaultTextStyle.of(tester.element(find.text('Edit'))).style.color,
        ink,
      );
      expect(
        (button.shape! as RoundedSuperellipseBorder).side.color,
        ink.withValues(alpha: ink.a * .5),
      );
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
    final sliderTheme = tester.element(find.byType(MSlider)).theme;
    expect(
      find.byType(MSlider),
      paints
        ..rrect(color: sliderTheme.colors.accent)
        ..rrect(color: sliderTheme.colors.fill)
        ..rrect(color: sliderTheme.colors.accent),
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

  testWidgets('MSlider clamps floating-point overshoot at max bound', (
    tester,
  ) async {
    var value = 0.3;
    await _pump(
      tester,
      const MuiDensity.touch(),
      SizedBox(
        width: 200,
        child: StatefulBuilder(
          builder: (_, setState) => MSlider(
            value: value,
            min: 0.3,
            max: 0.9,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byType(MSlider));
    await tester.tapAt(Offset(rect.right - 1, rect.center.dy));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(value, 0.9);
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
      (tester.widget<MInkWell>(ink).shape! as RoundedSuperellipseBorder)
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
        (tester.widget<MInkWell>(ink).shape! as RoundedSuperellipseBorder)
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
              tester.widget<MInkWell>(ink).shape! as RoundedSuperellipseBorder;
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
              (outline! as RoundedSuperellipseBorder).borderRadius,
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
          variant != .plain && variant != .danger && variant != .outlined,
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
        (
          MCircleButton(icon: const Icon(LucideIcons.plus), tone: tone),
          tone != .plain,
        ),
    ]) {
      await _pump(tester, const MuiDensity.touch(), button);
      await tester.pumpAndSettle();
      final ink = tester.widget<MInkWell>(find.byType(MInkWell));
      final color =
          ink.backgroundColor ??
          ((ink.child as DecoratedBox).decoration as ShapeDecoration).color!;
      expect(color.a > 0, filled, reason: '$button');
    }
  });

  testWidgets('disabled and busy outlined buttons keep their border', (
    tester,
  ) async {
    for (final busy in [false, true]) {
      await _pump(
        tester,
        const MuiDensity.pointer(),
        MButton(
          label: 'Save',
          variant: .outlined,
          busy: busy,
          onPressed: busy ? () {} : null,
        ),
      );
      final ink = find.byType(MInkWell);
      final theme = tester.element(ink).theme;
      final widget = tester.widget<MInkWell>(ink);
      expect(widget.backgroundColor, MColors.transparent);
      expect(
        (widget.shape! as RoundedSuperellipseBorder).side,
        BorderSide(color: theme.colors.border, width: theme.borders.thin),
      );
    }
  });

  testWidgets(
    'expanded touch hit target delivers press feedback to inner MInkWell and pointer diameter avoids 44px bloat',
    (tester) async {
      await _pump(
        tester,
        const MuiDensity.touch(),
        MButton(label: 'Save', size: .sm, variant: .tonal, onPressed: () {}),
      );
      final hit = tester.getRect(find.byType(MButton));
      final ink = find.byType(MInkWell);
      final theme = tester.element(ink).theme;
      final surface = find.descendant(
        of: ink,
        matching: find.byType(ColoredBox),
      );
      final touch = await tester.startGesture(
        hit.topCenter + const Offset(0, 2),
      );
      await tester.pump();
      expect(
        tester.widget<ColoredBox>(surface).color,
        theme.colors.accentSoftPressed,
      );
      await touch.up();
      await tester.pumpAndSettle();

      await _pump(
        tester,
        const MuiDensity.pointer(),
        MIconButton(
          diameter: 32,
          icon: const Icon(LucideIcons.plus),
          onPressed: () {},
        ),
      );
      expect(tester.getSize(find.byType(MIconButton)), const Size.square(32));
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness buttons paint the variant fill on hover and press',
      (tester) async {
        final theme = buildMuiTheme(brightness: brightness);
        final c = theme.colors;
        final d = c.danger;
        const clear = MColors.transparent;
        const icon = Icon(LucideIcons.plus);
        Future<void> check(
          Widget button,
          Color rest,
          Color hover,
          Color pressed,
          Color foreground,
        ) async {
          await tester.pumpWidget(
            MuiTestApp(
              theme: theme,
              home: Center(child: button),
            ),
          );
          await tester.pumpAndSettle();
          final ink = find.byType(MInkWell);
          final surface = find.descendant(
            of: ink,
            matching: find.byType(ColoredBox),
          );
          Color fill() => tester.widget<ColoredBox>(surface).color;
          expect(fill(), rest);
          expect(
            IconTheme.of(tester.element(find.byWidget(icon))).color,
            foreground,
          );
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: tester.getCenter(ink));
          await tester.pumpAndSettle();
          expect(fill(), hover);
          await mouse.removePointer();
          await tester.pumpAndSettle();
          expect(fill(), rest);
          final touch = await tester.startGesture(tester.getCenter(ink));
          await tester.pumpAndSettle();
          expect(fill(), pressed);
          await touch.up();
          await tester.pumpAndSettle();
          expect(fill(), rest);
        }

        expect(c.accentPressed, isNot(c.accentHover));
        expect(c.accentPressed, isNot(c.accent));
        expect(d.solidPressed, isNot(d.solidHover));
        expect(d.solidPressed, isNot(d.solid));

        for (final (variant, rest, hover, pressed, fg) in [
          (
            MButtonVariant.filled,
            c.accent,
            c.accentHover,
            c.accentPressed,
            c.onAccent,
          ),
          (
            MButtonVariant.tonal,
            c.accentSoft,
            c.accentSoftHover,
            c.accentSoftPressed,
            c.onAccentSoft,
          ),
          (
            MButtonVariant.outlined,
            clear,
            c.accentSoftSubtle,
            c.accentSoft,
            c.accentText,
          ),
          (
            MButtonVariant.plain,
            clear,
            c.accentSoft,
            c.accentSoftHover,
            c.accentText,
          ),
          (MButtonVariant.danger, clear, d.subtle, d.subtleHover, d.text),
          (
            MButtonVariant.dangerFilled,
            d.solid,
            d.solidHover,
            d.solidPressed,
            d.onSolid,
          ),
        ]) {
          await check(
            MButton(
              variant: variant,
              label: 'Action',
              icon: icon,
              onPressed: () {},
            ),
            rest,
            hover,
            pressed,
            fg,
          );
          if (variant == .outlined) {
            final shape =
                tester.widget<MInkWell>(find.byType(MInkWell)).shape!
                    as RoundedSuperellipseBorder;
            expect(
              shape.side,
              BorderSide(color: c.accentBorderHover, width: theme.borders.thin),
            );
          }
        }
        await check(
          MIconButton(tone: .filled, icon: icon, onPressed: () {}),
          c.accent,
          c.accentHover,
          c.accentPressed,
          c.onAccent,
        );
        await check(
          MCircleButton(tone: .filled, icon: icon, onPressed: () {}),
          c.accent,
          c.accentHover,
          c.accentPressed,
          c.onAccent,
        );
        for (final (tone, circleTone, rest, hover, pressed, fg) in [
          (
            MIconButtonTone.tonal,
            MCircleButtonTone.tonal,
            c.fill,
            c.fillHover,
            c.fillPressed,
            c.textMuted,
          ),
          (
            MIconButtonTone.plain,
            MCircleButtonTone.plain,
            clear,
            c.fill,
            c.fillHover,
            c.textMuted,
          ),
        ]) {
          await check(
            MIconButton(tone: tone, icon: icon, onPressed: () {}),
            rest,
            hover,
            pressed,
            fg,
          );
          await check(
            MCircleButton(tone: circleTone, icon: icon, onPressed: () {}),
            rest,
            hover,
            pressed,
            fg,
          );
        }
      },
    );
  }
}
