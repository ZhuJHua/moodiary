import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/testing.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      '$brightness frosted glass uses G2 superellipse with solid surface tint',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            brightness: brightness,
            accent: MuiAccent.blue,
            home: const Center(
              child: MGlassContainer(child: SizedBox.square(dimension: 48)),
            ),
          ),
        );
        final clip = tester.widget<ClipRSuperellipse>(
          find.descendant(
            of: find.byType(MGlassContainer),
            matching: find.byType(ClipRSuperellipse),
          ),
        );
        expect(clip.borderRadius, BorderRadius.circular(16));
        expect(
          find.descendant(
            of: find.byType(MGlassContainer),
            matching: find.byType(BackdropFilter),
          ),
          findsOneWidget,
        );
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(MGlassContainer),
            matching: find.byType(DecoratedBox),
          ),
        );
        final decoration = box.decoration as ShapeDecoration;
        expect(
          decoration.shape,
          RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        );
        final fillGradient = decoration.gradient! as LinearGradient;
        final dark = brightness == Brightness.dark;
        final gray = dark ? radixSlate.dark : radixSlate.light;
        final tint = dark ? gray.solid[1] : MColors.white;
        expect(fillGradient.colors, [
          tint.withValues(alpha: .66),
          tint.withValues(alpha: .52),
        ]);
        final backdrop = dark ? MColors.white : MColors.black;
        expect(
          fillGradient.colors.map(
            (color) => Color.alphaBlend(color, backdrop).toARGB32(),
          ),
          dark ? [0xFF676769, 0xFF878788] : [0xFFA8A8A8, 0xFF858585],
        );
        expect(
          find.descendant(
            of: find.byType(MGlassContainer),
            matching: find.byType(CustomPaint),
          ),
          paints..rsuperellipse(),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }

  testWidgets('frosted pill preserves stadium geometry and circle uses oval', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(
        home: Center(
          child: SizedBox(
            width: 240,
            height: 64,
            child: MGlassContainer.pill(child: SizedBox.expand()),
          ),
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(MGlassContainer),
        matching: find.byType(ClipRRect),
      ),
      findsOneWidget,
    );
    final pillBox = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(MGlassContainer),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect((pillBox.decoration as ShapeDecoration).shape, isA<StadiumBorder>());
    expect(
      find.descendant(
        of: find.byType(MGlassContainer),
        matching: find.byType(CustomPaint),
      ),
      paints..rrect(),
    );

    await tester.pumpWidget(
      const MuiTestApp(
        home: Center(
          child: MGlassContainer.circle(child: SizedBox.square(dimension: 48)),
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(MGlassContainer),
        matching: find.byType(ClipOval),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(MGlassContainer),
        matching: find.byType(CustomPaint),
      ),
      paints..circle(),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
