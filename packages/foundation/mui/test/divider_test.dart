import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('zero-space hairline paints with directional insets', (
    tester,
  ) async {
    final theme = buildMuiTheme(brightness: .light);
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        MuiTestApp(
          theme: theme,
          home: MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2),
            child: Directionality(
              textDirection: direction,
              child: const Center(
                child: SizedBox(
                  width: 100,
                  child: MDivider(space: 0, indent: 16, endIndent: 4),
                ),
              ),
            ),
          ),
        ),
      );
      final divider = find.byType(MDivider);
      final line = find.descendant(
        of: divider,
        matching: find.byType(ColoredBox),
      );
      expect(tester.getSize(divider), const Size(100, 0));
      expect(tester.getSize(line), const Size(80, .5));
      expect(
        tester.getTopLeft(line).dx - tester.getTopLeft(divider).dx,
        direction == TextDirection.ltr ? 16 : 4,
      );
      expect(
        tester.widget<ColoredBox>(line).color,
        theme.colors.outlineVariant,
      );
    }
  });
  testWidgets('labeled vertical rule reserves its specified space', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(
        home: Center(
          child: SizedBox(
            height: 160,
            child: MDivider.vertical(space: 40, thickness: 2, label: 'Today'),
          ),
        ),
      ),
    );
    final lines = find.descendant(
      of: find.byType(MDivider),
      matching: find.byType(ColoredBox),
    );
    expect(lines, findsNWidgets(2));
    expect(tester.getSize(lines.first).width, 2);
    expect(tester.getSize(find.byType(MDivider)), const Size(40, 160));
    expect(find.bySemanticsLabel('Today'), findsOneWidget);
  });
}
