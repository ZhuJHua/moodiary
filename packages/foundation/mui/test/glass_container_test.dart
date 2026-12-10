import 'package:flutter_test/flutter_test.dart';
import 'package:glassmorphism/glassmorphism.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/testing.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness frosted glass composites a solid surface tint', (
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
      final tint = dark ? gray.solid[1] : MColors.white;
      final divider = gray.alpha[5];
      expect(glass.linearGradient.colors, [
        tint.withValues(alpha: .66),
        tint.withValues(alpha: .52),
      ]);
      final backdrop = dark ? MColors.white : MColors.black;
      expect(
        glass.linearGradient.colors.map(
          (color) => Color.alphaBlend(color, backdrop).toARGB32(),
        ),
        dark ? [0xFF676769, 0xFF878788] : [0xFFA8A8A8, 0xFF858585],
      );
      expect(glass.borderGradient.colors, [
        divider,
        divider.withValues(alpha: divider.a * .45),
      ]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }
}
