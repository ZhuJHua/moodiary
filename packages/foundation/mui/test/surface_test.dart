import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MSurface', () {
    testWidgets(
      'supplies scoped background, typography, icon theme, and clip',
      (tester) async {
        final theme = buildMuiTheme(brightness: .light);
        const innerColor = Color(0xFF556677);
        await tester.pumpWidget(
          MuiTestApp(
            theme: theme,
            home: const Center(
              child: MSurface.outlined(
                child: MSurface.floating(
                  radius: 12,
                  color: innerColor,
                  child: Text('inside'),
                ),
              ),
            ),
          ),
        );

        final outer = tester.element(find.byType(MSurface).first);
        final inner = tester.element(find.byType(MSurface).last);
        final leaf = tester.element(find.text('inside'));
        expect(MSurface.backgroundColorOf(outer), isNull);
        expect(MSurface.backgroundColorOf(inner), theme.colors.fillSubtle);
        expect(MSurface.backgroundColorOf(leaf), innerColor);
        expect(
          DefaultTextStyle.of(leaf).style,
          theme.typography.bodyMedium.text,
        );
        expect(IconTheme.of(leaf).color, theme.colors.text);

        final clips = tester.widgetList<ClipRSuperellipse>(
          find.descendant(
            of: find.byType(MSurface),
            matching: find.byType(ClipRSuperellipse),
          ),
        );
        expect(clips.first.borderRadius, BorderRadius.circular(16));
        expect(clips.last.borderRadius, BorderRadius.circular(12));
      },
    );

    testWidgets(
      'respects Clip.none and custom radius on interactive outlines',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: MSurface.outlined(
                radius: 18,
                clipBehavior: Clip.none,
                onTap: () {},
                child: const Text('Tap'),
              ),
            ),
          ),
        );
        expect(
          find.descendant(
            of: find.byType(MSurface),
            matching: find.byType(ClipRSuperellipse),
          ),
          findsNothing,
        );
        expect(
          tester.widget<MInkWell>(find.byType(MInkWell)).borderRadius,
          BorderRadius.circular(18),
        );
      },
    );

    testWidgets(
      'action surface reserves hit target inside margin and handles gestures',
      (tester) async {
        var taps = 0;
        var holds = 0;
        const density = MuiDensity.touch();
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: Center(
              child: MSurface.floating(
                margin: const EdgeInsets.all(8),
                onTap: () => taps++,
                onLongPress: () => holds++,
                child: const SizedBox.square(dimension: 4),
              ),
            ),
          ),
        );
        final rect = tester.getRect(find.byType(MSurface));
        expect(rect.size, Size.square(density.hitTarget + 16));

        // Inside margin (outside surface) does not fire.
        await tester.tapAt(rect.centerLeft + const Offset(4, 0));
        expect(taps, 0);

        // Inside hit target fires tap and long press.
        await tester.tapAt(rect.center);
        await tester.longPressAt(rect.center);
        await tester.pumpAndSettle();
        expect((taps, holds), (1, 1));
      },
    );

    testWidgets('elevated surface shields taps from widgets underneath', (
      tester,
    ) async {
      var behind = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: Stack(
            alignment: Alignment.center,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => behind++,
                child: const SizedBox.expand(),
              ),
              const MSurface(
                elevation: 8,
                child: SizedBox.square(dimension: 80),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(tester.getCenter(find.byType(MSurface)));
      expect(behind, 0);
      await tester.tapAt(const Offset(10, 10));
      expect(behind, 1);
    });
  });
}
