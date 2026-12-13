import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:skeletonizer/skeletonizer.dart'
    show SkeletonizerConfig, SolidColorEffect;

void main() {
  group('MDelayedLoading', () {
    testWidgets('skips placeholder when loading finishes before delay', (
      tester,
    ) async {
      final builds = <bool>[];
      Widget build(bool loading) => MDelayedLoading(
        loading: loading,
        minVisible: const Duration(seconds: 1),
        builder: (_, visible) {
          builds.add(visible);
          return const SizedBox();
        },
      );

      await tester.pumpWidget(build(true));
      await tester.pumpWidget(
        build(false),
        duration: const Duration(milliseconds: 250),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(builds, [false, false]);
    });

    testWidgets(
      'holds placeholder for minVisible, cancels hide on reload, and resets on loadKey change',
      (tester) async {
        Future<void> show(bool loading, int request) => tester.pumpWidget(
          MDelayedLoading(
            loading: loading,
            loadKey: request,
            minVisible: const Duration(milliseconds: 500),
            builder: (_, visible) => SizedBox(key: ValueKey(visible)),
          ),
        );
        final visible = find.byKey(const ValueKey(true));

        await show(true, 0);
        await tester.pump(const Duration(milliseconds: 299));
        expect(visible, findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(visible, findsOneWidget);

        // Hold for remaining minVisible after loading completes.
        await tester.pump(const Duration(milliseconds: 200));
        await show(false, 0);
        await tester.pump(const Duration(milliseconds: 299));
        expect(visible, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1));
        expect(visible, findsNothing);

        // Reloading during the hold keeps placeholder visible until done.
        await show(true, 1);
        await tester.pump(const Duration(milliseconds: 300));
        await show(false, 1);
        await tester.pump(const Duration(milliseconds: 250));
        await show(true, 1);
        await tester.pump(const Duration(milliseconds: 250));
        expect(visible, findsOneWidget);
        await show(false, 1);
        expect(visible, findsNothing);

        // Changing loadKey restarts the reveal delay.
        await show(true, 2);
        await tester.pump(const Duration(milliseconds: 200));
        await show(true, 3);
        await tester.pump(const Duration(milliseconds: 299));
        expect(visible, findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(visible, findsOneWidget);

        // Disposing while active leaves no pending timer errors.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('shows immediately when delay is zero', (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: MDelayedLoading(
            loading: true,
            delay: Duration.zero,
            builder: (_, showLoading) =>
                MSkeleton(enabled: showLoading, child: const Text('Content')),
          ),
        ),
      );
      expect(tester.widget<MSkeleton>(find.byType(MSkeleton)).enabled, isTrue);
    });
  });

  group('MSkeleton', () {
    testWidgets('uses static solid bones following app brightness', (
      tester,
    ) async {
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(
          MuiTestApp(
            brightness: brightness,
            themeAnimationStyle: AnimationStyle.noAnimation,
            home: MediaQuery(
              data: MediaQueryData(
                platformBrightness: brightness == .light ? .dark : .light,
              ),
              child: const MSkeleton(enabled: true, child: Text('Content')),
            ),
          ),
        );
        final config = tester
            .widget<SkeletonizerConfig>(find.byType(SkeletonizerConfig))
            .data;
        expect(config.brightness, brightness);
        final effect = config.resolveEffect(brightness);
        expect(effect, isA<SolidColorEffect>());
        expect(effect.duration, Duration.zero);
        await tester.pumpAndSettle();
        expect(tester.binding.transientCallbackCount, 0);
      }
    });
  });
}
