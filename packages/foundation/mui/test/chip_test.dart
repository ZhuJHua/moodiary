import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<void> _pump(WidgetTester tester, MChip chip, {double scale = 1}) =>
    tester.pumpWidget(
      MuiTestApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Center(child: chip),
        ),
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
        find.descendant(of: chip, matching: find.byType(DecoratedBox)).first,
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
    ShapeDecoration decoration() =>
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: chip,
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as ShapeDecoration;
    Color? fill() => decoration().color;
    Color? outline() {
      final side = (decoration().shape as StadiumBorder).side;
      return side == BorderSide.none ? null : side.color;
    }

    var taps = 0;
    void tap() => taps++;
    await _pump(tester, MChip(label: 'Travel', onTap: tap));
    final colors = tester.element(chip).theme.colors;
    final width = tester.getSize(chip).width;
    expect(fill(), colors.fillStrong);
    expect(outline(), isNull);
    await tester.tap(chip);
    expect(taps, 1);
    await _pump(tester, MChip(label: 'Travel', selected: true, onTap: tap));
    expect(fill(), colors.selected);
    expect(outline(), colors.textMuted);
    expect(tester.getSize(chip).width, width);
    await _pump(tester, MChip(label: 'Create', variant: .ghost, onTap: tap));
    expect(fill(), MColors.transparent);
    expect(
      find.semantics.byLabel('Create').evaluate().single,
      isSemantics(hasSelectedState: false),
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
}
