import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';

import 'support/pump.dart';

void main() {
  testWidgets('selected metadata title and subtitle use the soft accent ink', (
    tester,
  ) async {
    await tester.pumpWidget(
      muiTestApp(
        MetaTile<String>(
          selected: true,
          leading: const Icon(LucideIcons.hash),
          title: 'Title',
          subtitle: 'Subtitle',
          onTap: () {},
          entries: const [],
          onSelected: (_) {},
        ),
      ),
    );
    final colors = tester.element(find.text('Title')).theme.colors;
    for (final label in ['Title', 'Subtitle']) {
      expect(
        tester.widget<Text>(find.text(label)).style!.color,
        colors.onAccentSoft,
      );
    }
  });

  testWidgets(
    'MetaBadge uses G2 corners strictly smaller than enclosing MetaTile surface on touch and pointer densities',
    (tester) async {
      for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
        final base = buildMuiTheme(brightness: .light);
        final theme = base.copyWith(
          tokens: base.tokens.copyWith(density: density),
        );
        await tester.pumpWidget(
          muiTestApp(
            MuiTheme(
              data: theme,
              child: MetaTile<String>(
                leading: const MetaBadge(
                  icon: LucideIcons.hash,
                  background: MColors.black,
                  foreground: MColors.white,
                ),
                title: 'Title',
                subtitle: 'Subtitle',
                onTap: () {},
                entries: const [],
                onSelected: (_) {},
              ),
            ),
          ),
        );
        final badgeBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(MetaBadge),
            matching: find.byType(DecoratedBox),
          ),
        );
        final decoration = badgeBox.decoration as ShapeDecoration;
        final shape = decoration.shape as RoundedSuperellipseBorder;
        final radius = shape.borderRadius.resolve(TextDirection.ltr).topLeft.x;
        final outer = theme.containerRadius(.group);
        expect(radius, lessThan(outer));
        expect(radius, greaterThan(0));
      }
    },
  );
}
