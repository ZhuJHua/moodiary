import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MGlassContainer', () {
    testWidgets('pointer cards use a raised surface in light and dark themes', (
      tester,
    ) async {
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            brightness: brightness,
            home: const Center(
              child: MGlassContainer.card(child: Text('Composer')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
        final context = tester.element(find.text('Composer'));
        expect(
          MSurface.backgroundColorOf(context),
          context.theme.colors.raised,
        );
        expect(
          MSurface.radiusOf(context),
          context.theme.containerBorderRadius(.modal),
        );
      }
    });
    testWidgets('uses G2 superellipse, stadium pill, and circle shapes', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MuiTestApp(
          home: Center(
            child: MGlassContainer(child: SizedBox.square(dimension: 48)),
          ),
        ),
      );
      expect(
        tester
            .widget<ClipRSuperellipse>(
              find.descendant(
                of: find.byType(MGlassContainer),
                matching: find.byType(ClipRSuperellipse),
              ),
            )
            .borderRadius,
        BorderRadius.circular(16),
      );
      expect(
        find.descendant(
          of: find.byType(MGlassContainer),
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );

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
      final pillBox = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(MGlassContainer),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(
        (pillBox.decoration as ShapeDecoration).shape,
        isA<StadiumBorder>(),
      );

      await tester.pumpWidget(
        const MuiTestApp(
          home: Center(
            child: MGlassContainer.circle(
              child: SizedBox.square(dimension: 48),
            ),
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
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('MGlassPrivacyOverlay', () {
    testWidgets('toggles privacy mask on lifecycle changes and isEnabled', (
      tester,
    ) async {
      var enabled = true;
      Future<void> show() => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MGlassPrivacyOverlay(
            isEnabled: () => enabled,
            child: const SizedBox.expand(),
          ),
        ),
      );
      Future<void> change(AppLifecycleState state) async {
        tester.binding.handleAppLifecycleStateChanged(state);
        tester.binding.scheduleForcedFrame();
        await tester.pump();
      }

      await show();
      final mask = find.byType(BackdropFilter);
      expect(mask, findsNothing);

      await change(.inactive);
      expect(mask, findsOneWidget);

      enabled = false;
      await show();
      expect(mask, findsNothing);

      enabled = true;
      await change(.paused);
      expect(mask, findsOneWidget);
      await change(.resumed);
      expect(mask, findsNothing);

      // Unmounting while inactive disposes lifecycle observer cleanly.
      await change(.inactive);
      await tester.pumpWidget(const SizedBox());
      await change(.resumed);
      expect(tester.takeException(), isNull);
    });
  });
}
