import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_tile_frame.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('selected rows and cards use soft accent interaction colors', (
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
        final ink = tester.widget<MInkWell>(
          find.descendant(of: frame, matching: find.byType(MInkWell)),
        );
        expect(
          (ink.backgroundColor, ink.hoverColor, ink.pressedColor),
          (colors.accentSoft, colors.accentSoftHover, colors.accentSoftPressed),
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
