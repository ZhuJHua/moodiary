import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _pump(WidgetTester tester, MChip chip, {double scale = 1}) =>
    tester.pumpWidget(
      MuiTestApp(
        accent: .blue,
        textScaler: TextScaler.linear(scale),
        home: Center(child: chip),
      ),
    );

void main() {
  for (final pointer in [false, true]) {
    testWidgets('removable chip visual and hit bounds with pointer=$pointer', (
      tester,
    ) async {
      var removed = false;
      await tester.pumpWidget(
        MuiTestApp(
          density: pointer
              ? const MuiDensity.pointer()
              : const MuiDensity.touch(),
          home: Center(
            child: MChip(
              label: 'Travel',
              onTap: () {},
              onRemove: () => removed = true,
            ),
          ),
        ),
      );
      final chip = find.byType(MChip);
      final bounds = tester.getRect(chip);
      final surface = tester.getRect(
        find.descendant(of: chip, matching: find.byType(MInkWell)).first,
      );
      expect(surface.height, pointer ? 24 : 32);
      expect(bounds.height, pointer ? 24 : 48);
      await tester.tapAt(
        pointer
            ? tester.getCenter(find.byIcon(LucideIcons.x))
            : bounds.bottomRight - const Offset(1, 1),
      );
      expect(removed, isTrue);
    });
  }

  testWidgets('minimum heights are exact and grow with scaled text', (
    tester,
  ) async {
    for (final (size, height) in [
      (MChipSize.small, 32),
      (MChipSize.medium, 36),
    ]) {
      final chip = MChip(label: 'Travel', size: size, onTap: () {});
      await _pump(tester, chip);
      expect(tester.getSize(find.byType(MChip)).height, height);
      await _pump(tester, chip, scale: 2);
      expect(tester.getSize(find.byType(MChip)).height, greaterThan(height));
    }
  });

  testWidgets('tonal, selected, ghost and disabled states use scheme colors', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final chip = find.byType(MChip);
    MInkWell ink() => tester.widget<MInkWell>(find.byType(MInkWell));
    Color? fill() => tester
        .widget<ColoredBox>(
          find.descendant(of: chip, matching: find.byType(ColoredBox)),
        )
        .color;
    var taps = 0;
    void tap() => taps++;
    await _pump(tester, MChip(label: 'Travel', onTap: tap));
    final colors = tester.element(chip).theme.colors;
    final width = tester.getSize(chip).width;
    expect(fill(), colors.fill);
    expect(
      (ink().hoverColor, ink().pressedColor),
      (colors.fillHover, colors.fillPressed),
    );
    await tester.tap(chip);
    expect(taps, 1);
    await tester.pumpAndSettle();
    await _pump(tester, MChip(label: 'Travel', selected: true, onTap: tap));
    expect(fill(), colors.accentSoft);
    expect(
      (ink().hoverColor, ink().pressedColor),
      (colors.accentSoftHover, colors.accentSoftPressed),
    );
    expect(
      DefaultTextStyle.of(tester.element(find.text('Travel'))).style.color,
      colors.onAccentSoft,
    );
    expect(tester.getSize(chip).width, width);
    await _pump(tester, MChip(label: 'Create', variant: .ghost, onTap: tap));
    expect(fill(), MColors.transparent);
    expect(
      (ink().hoverColor, ink().pressedColor),
      (colors.fill, colors.fillHover),
    );
    expect(
      find.semantics.byLabel('Create').evaluate().single,
      isSemantics(hasSelectedState: true, isSelected: false),
    );
    await _pump(tester, const MChip(label: 'Travel'));
    expect(fill(), colors.text.withValues(alpha: 0.10));
    expect(
      find.semantics.byLabel('Travel').evaluate().single,
      isSemantics(hasEnabledState: true, isEnabled: false, hasTapAction: false),
    );
    await tester.tap(chip);
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('selected chip and remove button have independent actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    var removals = 0;
    await _pump(
      tester,
      MChip(
        label: 'Travel',
        semanticLabel: 'Travel tag',
        selected: true,
        onTap: () => taps++,
        onRemove: () => removals++,
        removeTooltip: 'Remove Travel',
      ),
    );
    expect(
      find.semantics.byLabel('Travel tag').evaluate().single,
      isSemantics(
        isButton: true,
        isSelected: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      find.semantics.byLabel('Remove Travel').evaluate().single,
      isSemantics(isButton: true, hasTapAction: true),
    );
    await tester.tap(find.byIcon(LucideIcons.x));
    expect((taps, removals), (0, 1));
    tester.semantics.tap(find.semantics.byLabel('Travel tag'));
    expect((taps, removals), (1, 1));
    await tester.tap(find.text('Travel'));
    expect((taps, removals), (2, 1));
    await _pump(tester, MChip(label: 'Travel', onRemove: () => removals++));
    expect(find.semantics.byLabel('Delete'), findsOneWidget);
    expect(
      find.semantics.byLabel('Travel').evaluate().single,
      isSemantics(isButton: false, hasEnabledState: false),
    );
    final context = tester.element(find.byType(MChip));
    expect(
      DefaultTextStyle.of(tester.element(find.text('Travel'))).style.color,
      context.theme.colors.textMuted,
    );
    await tester.tap(find.byIcon(LucideIcons.x));
    expect((taps, removals), (2, 2));
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  for (final variant in MChipVariant.values) {
    testWidgets('selected gray $variant chip uses solid accent', (
      tester,
    ) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: MChip(
            label: 'Travel',
            variant: variant,
            selected: true,
            onTap: () {},
          ),
        ),
      );
      final context = tester.element(find.text('Travel'));
      final colors = context.theme.colors;
      final ink = tester.widget<MInkWell>(find.byType(MInkWell));
      expect(
        (ink.backgroundColor, ink.hoverColor, ink.pressedColor),
        (colors.accent, colors.accentHover, colors.accentPressed),
      );
      expect(DefaultTextStyle.of(context).style.color, colors.onAccent);
      expect(
        tester.getSemantics(find.byType(MChip)),
        isSemantics(isSelected: true),
      );
    });
  }

  testWidgets('pointer chips use compact metrics', (tester) async {
    for (final size in MChipSize.values) {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          home: MScaffold(
            body: Center(
              child: MChip(label: 'Tag', size: size),
            ),
          ),
        ),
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
  });

  testWidgets(
    'chip bar uses accent soft for the selection and retains the category dot',
    (tester) async {
      const category = Color(0xFF00AB55);
      await tester.pumpWidget(
        MuiTestApp(
          accent: .violet,
          home: Center(
            child: MChipBar<int>(
              selected: 1,
              onSelected: (_) {},
              items: const [
                MChipData(value: 1, label: 'Work', accentColor: category),
                MChipData(value: 2, label: 'Travel'),
              ],
            ),
          ),
        ),
      );
      final colors = tester.element(find.byType(MChipBar<int>)).theme.colors;
      for (final (label, rest, hover, pressed, fg) in [
        (
          'Work',
          colors.accentSoft,
          colors.accentSoftHover,
          colors.accentSoftPressed,
          colors.onAccentSoft,
        ),
        (
          'Travel',
          colors.fill,
          colors.fillHover,
          colors.fillPressed,
          colors.textMuted,
        ),
      ]) {
        final labelFinder = find.text(label);
        final ink = tester.widget<MInkWell>(
          find.ancestor(of: labelFinder, matching: find.byType(MInkWell)),
        );
        expect(
          (ink.backgroundColor, ink.hoverColor, ink.pressedColor),
          (rest, hover, pressed),
        );
        expect(
          DefaultTextStyle.of(tester.element(labelFinder)).style.color,
          fg,
        );
      }
      final dot = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect((dot.decoration as BoxDecoration).color, category);
    },
  );

  testWidgets(
    'gray chip bar gives the selected icon and label the solid foreground',
    (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: MChipBar<int>(
            items: const [
              MChipData(value: 1, label: 'Work', icon: LucideIcons.bookOpen),
            ],
            selected: 1,
            onSelected: (_) {},
          ),
        ),
      );
      final label = tester.element(find.text('Work'));
      final colors = label.theme.colors;
      final ink = tester.widget<MInkWell>(find.byType(MInkWell));
      expect(
        (ink.backgroundColor, ink.hoverColor, ink.pressedColor),
        (colors.accent, colors.accentHover, colors.accentPressed),
      );
      expect(DefaultTextStyle.of(label).style.color, colors.onAccent);
      expect(
        tester.widget<Icon>(find.byIcon(LucideIcons.bookOpen)).color,
        colors.onAccent,
      );
    },
  );

  testWidgets('chip wheel and paging follow actual scroll extents', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.pointer(),
        home: MScaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 180,
              child: MChipBar<int>(
                items: List.generate(
                  10,
                  (index) => MChipData(value: index, label: 'Item $index'),
                ),
                selected: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final left = find.byIcon(LucideIcons.chevronLeft);
    final right = find.byIcon(LucideIcons.chevronRight);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(left, findsNothing);
    expect(right, findsOneWidget);
    final center = tester.getCenter(find.byType(ListView));
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 50)),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, 50);
    expect(left, findsOneWidget);
    await tester.tap(right);
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(50 + 180 * .8, .1));
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(30, 0)),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(80 + 180 * .8, .1));
    for (var page = 0; page < 12 && right.evaluate().isNotEmpty; page++) {
      await tester.tap(right);
      await tester.pumpAndSettle();
    }
    expect(right, findsNothing);
  });

  testWidgets(
    'touch chip bar supports mouse wheel horizontal scroll and hands off at edges',
    (tester) async {
      final vertical = ScrollController();
      addTearDown(vertical.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.touch(),
          home: MScaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 180,
                height: 200,
                child: ListView(
                  controller: vertical,
                  children: [
                    MChipBar<int>(
                      items: List.generate(
                        10,
                        (index) =>
                            MChipData(value: index, label: 'Item $index'),
                      ),
                      selected: 0,
                      onSelected: (_) {},
                    ),
                    const SizedBox(height: 800),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final chipScroll = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(MChipBar<int>),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      final center = tester.getCenter(find.byType(MChipBar<int>));
      // At start edge, scrolling up (negative dy) hands off to outer vertical list (stays 0).
      await tester.sendEventToBinding(
        PointerScrollEvent(position: center, scrollDelta: const Offset(0, 60)),
      );
      await tester.pumpAndSettle();
      expect(chipScroll.pixels, 60);
      expect(vertical.offset, 0);
      // Scroll to the end of the chip bar.
      chipScroll.jumpTo(chipScroll.maxScrollExtent);
      await tester.pump();
      // At end edge, further downward mouse wheel hands off to the parent vertical list.
      await tester.sendEventToBinding(
        PointerScrollEvent(position: center, scrollDelta: const Offset(0, 60)),
      );
      await tester.pumpAndSettle();
      expect(vertical.offset, greaterThan(0));
    },
  );

  testWidgets('touch MChipBar overflow fade hugs trailing edge in RTL', (
    tester,
  ) async {
    await tester.pumpWidget(
      MuiTestApp(
        density: const MuiDensity.touch(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MScaffold(
            body: SizedBox(
              width: 180,
              child: MChipBar<int>(
                items: List.generate(
                  6,
                  (i) => MChipData(value: i, label: 'Tag $i'),
                ),
                selected: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    final fadeFinder = find.descendant(
      of: find.byType(MChipBar<int>),
      matching: find.byType(PositionedDirectional),
    );
    expect(fadeFinder, findsOneWidget);
    final barRect = tester.getRect(find.byType(MChipBar<int>));
    final fadeRect = tester.getRect(fadeFinder);
    expect(fadeRect.left, closeTo(barRect.left, 0.5));
    final decoration =
        tester
                .widget<Container>(
                  find.descendant(
                    of: fadeFinder,
                    matching: find.byType(Container),
                  ),
                )
                .decoration!
            as BoxDecoration;
    final gradient = decoration.gradient! as LinearGradient;
    expect(gradient.begin, AlignmentDirectional.centerStart);
    expect(gradient.end, AlignmentDirectional.centerEnd);
  });
}
