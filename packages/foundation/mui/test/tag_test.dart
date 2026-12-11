import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  for (final accent in [MuiAccent.gray, MuiAccent.blue]) {
    for (final tone in MTagTone.values) {
      testWidgets(
        '$accent $tone tag uses its color pair and exposes a static label',
        (tester) async {
          await tester.pumpWidget(
            MuiTestApp(
              accent: accent,
              home: Center(
                child: MTag(
                  label: 'Draft',
                  icon: LucideIcons.bookOpen,
                  tone: tone,
                ),
              ),
            ),
          );
          final tag = find.byType(MTag);
          final colors = tester.element(tag).theme.colors;
          final (fill, foreground) = switch (tone) {
            .neutral => (colors.fill, colors.textMuted),
            .selected when accent == MuiAccent.gray => (
              colors.accent,
              colors.onAccent,
            ),
            .selected => (colors.accentSoft, colors.onAccentSoft),
            .danger => (colors.danger.subtle, colors.danger.onSubtle),
            .inverse => (colors.inverse, colors.onInverse),
          };
          final decoration =
              tester
                      .widget<DecoratedBox>(
                        find.descendant(
                          of: tag,
                          matching: find.byType(DecoratedBox),
                        ),
                      )
                      .decoration
                  as ShapeDecoration;
          expect(decoration.color, fill);
          expect(
            tester.widget<Text>(find.text('Draft')).style?.color,
            foreground,
          );
          expect(
            tester.widget<Icon>(find.byIcon(LucideIcons.bookOpen)).color,
            foreground,
          );
          expect(
            tester.getSemantics(find.text('Draft')),
            isSemantics(label: 'Draft', isButton: false, hasTapAction: false),
          );
        },
      );
    }
  }

  testWidgets('iconColor tints only the icon', (tester) async {
    const tint = Color(0xFF3366FF);
    await tester.pumpWidget(
      const MuiTestApp(
        home: Center(
          child: MTag(
            label: '3',
            icon: LucideIcons.arrowUpRight,
            iconColor: tint,
          ),
        ),
      ),
    );
    final colors = tester.element(find.byType(MTag)).theme.colors;
    expect(tester.widget<Icon>(find.byType(Icon)).color, tint);
    expect(tester.widget<Text>(find.text('3')).style?.color, colors.textMuted);
  });
}
