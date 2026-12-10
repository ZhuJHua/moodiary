import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('selected rows and cards blend 60% of the selection tint', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      for (final card in [false, true]) {
        await tester.pumpWidget(
          MuiTestApp(
            brightness: brightness,
            accent: .blue,
            home: DiaryTileFrame(
              card: card,
              selected: true,
              child: const Text('Diary entry'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final frame = find.byType(DiaryTileFrame);
        final colors = tester.element(frame).theme.colors;
        final container = tester.widget<AnimatedContainer>(
          find.descendant(of: frame, matching: find.byType(AnimatedContainer)),
        );
        expect(colors.selected.a, lessThan(1));
        expect(
          (container.decoration! as BoxDecoration).color,
          Color.alphaBlend(
            colors.selected.withValues(alpha: colors.selected.a * 0.6),
            card ? colors.fillSubtle : colors.background,
          ),
        );
      }
    }
  });

  testWidgets('diary card exposes selection only while selecting', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      Future<void> mount(bool selecting, bool selected) => tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: DiaryTileFrame(
              selecting: selecting,
              selected: selected,
              onTap: () {},
              child: const Text('Diary entry'),
            ),
          ),
        ),
      );
      final card = find
          .descendant(
            of: find.byType(DiaryTileFrame),
            matching: find.byType(Semantics),
          )
          .first;
      for (final selected in [false, true]) {
        await mount(true, selected);
        expect(
          tester.getSemantics(card),
          matchesSemantics(
            label: 'Diary entry',
            hasSelectedState: true,
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasFocusAction: true,
            isSelected: selected,
            hasTapAction: true,
          ),
        );
      }
      await mount(false, false);
      expect(
        tester.getSemantics(card),
        matchesSemantics(
          label: 'Diary entry',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasFocusAction: true,
          hasTapAction: true,
        ),
      );
    } finally {
      semantics.dispose();
    }
  });
}
