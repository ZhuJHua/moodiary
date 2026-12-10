import 'package:flutter_test/flutter_test.dart';
import 'package:glassmorphism/glassmorphism.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/testing.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness frosted glass attenuates tint and border alpha', (
      tester,
    ) async {
      await tester.pumpWidget(
        MuiTestApp(
          brightness: brightness,
          accent: MuiAccent.blue,
          home: const MGlassContainer(child: SizedBox.square(dimension: 48)),
        ),
      );
      final glass = tester.widget<GlassmorphicContainer>(
        find.byType(GlassmorphicContainer),
      );
      final dark = brightness == Brightness.dark;
      final gray = dark ? radixSlate.dark : radixSlate.light;
      final tint = dark ? gray.alpha[2] : MColors.white;
      final divider = gray.alpha[5];
      expect(glass.linearGradient.colors, [
        tint.withValues(alpha: tint.a * .66),
        tint.withValues(alpha: tint.a * .52),
      ]);
      expect(glass.borderGradient.colors, [
        divider,
        divider.withValues(alpha: divider.a * .45),
      ]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }
}
