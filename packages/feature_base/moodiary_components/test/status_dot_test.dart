import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';

void main() {
  testWidgets('dot and glow follow the supplied status color', (tester) async {
    final colors = buildMuiTheme(brightness: .light).colors;
    for (final color in [colors.border, colors.success.text]) {
      await tester.pumpWidget(Center(child: StatusDot(color: color)));

      final dot = find.byType(StatusDot);
      expect(tester.getSize(dot), const Size.square(8));
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: dot, matching: find.byType(DecoratedBox)),
      );
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
      expect(decoration.color, color);
      final glow = decoration.boxShadow!.single;
      expect(glow.color, color.withValues(alpha: 0.6));
      expect(glow.blurRadius, 8);
    }
  });
}
