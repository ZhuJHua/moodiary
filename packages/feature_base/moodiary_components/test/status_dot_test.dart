import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';

import 'support/pump.dart';

void main() {
  testWidgets('status glow attenuates the supplied color', (tester) async {
    final color = resolveColorScheme(
      Brightness.light,
      MuiAccent.blue,
    ).info.text;
    await tester.pumpWidget(muiTestApp(StatusDot(color: color)));
    final dot = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(StatusDot),
        matching: find.byType(DecoratedBox),
      ),
    );
    final decoration = dot.decoration as BoxDecoration;
    expect(decoration.color, color);
    expect(
      decoration.boxShadow!.single.color,
      color.withValues(alpha: color.a * .6),
    );
  });
}
