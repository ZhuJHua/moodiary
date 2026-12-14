import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Future<BuildContext> _mountScope(
  WidgetTester tester,
  MHapticsDriver driver, {
  bool enabled = true,
}) async {
  late BuildContext ctx;
  await tester.pumpWidget(
    MuiTestApp(
      hapticsEnabled: enabled,
      hapticsDriver: driver,
      home: MScaffold(
        body: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
  return ctx;
}

void main() {
  group('MHapticsScope and MHaptics', () {
    testWidgets(
      'nested scope overrides enabled while preserving parent driver',
      (tester) async {
        final events = <MHapticType>[];
        final MHapticsDriver driver = events.add;
        late BuildContext outer, disabled, reenabled;
        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: driver,
            home: Builder(
              builder: (o) {
                outer = o;
                return MHapticsScope(
                  enabled: false,
                  child: Builder(
                    builder: (d) {
                      disabled = d;
                      return MHapticsScope(
                        enabled: true,
                        child: Builder(
                          builder: (r) {
                            reenabled = r;
                            return const SizedBox.shrink();
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        );
        expect(MHapticsScope.isEnabledOf(outer), isTrue);
        expect(MHapticsScope.isEnabledOf(disabled), isFalse);
        expect(MHapticsScope.readDriver(disabled), same(driver));
        expect(MHapticsScope.readDriver(reenabled), same(driver));

        MHaptics.selection(outer);
        MHaptics.selection(disabled);
        MHaptics.light(reenabled);
        expect(events, [MHapticType.selection, MHapticType.light]);
      },
    );

    testWidgets('silences triggers when disabled or on desktop platforms', (
      tester,
    ) async {
      final events = <MHapticType>[];
      final disabled = await _mountScope(tester, events.add, enabled: false);
      for (final type in MHapticType.values) {
        MHaptics.trigger(disabled, type);
      }
      expect(events, isEmpty);

      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final platform in const [
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        final ctx = await _mountScope(tester, events.add);
        MHaptics.selection(ctx);
        MHaptics.heavy(ctx);
      }
      expect(events, isEmpty);
    });

    testWidgets('suppresses triggers under mouse input and restores on touch', (
      tester,
    ) async {
      final events = <MHapticType>[];
      final ctx = await _mountScope(tester, events.add);
      MHaptics.selection(ctx);
      expect(events, [MHapticType.selection]);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(20, 20));
      await mouse.moveTo(const Offset(40, 40));
      MHaptics.selection(ctx);
      expect(events, [MHapticType.selection]);
      await tester.pump();
      await mouse.removePointer();

      final touch = await tester.createGesture(kind: PointerDeviceKind.touch);
      await touch.down(const Offset(50, 50));
      MHaptics.light(ctx);
      expect(events, [MHapticType.selection, MHapticType.light]);
      await touch.up();
      await tester.pump();
    });

    testWidgets('swallows sync and async platform errors from driver', (
      tester,
    ) async {
      var value = false;
      Object error = PlatformException(code: 'unavailable');
      var asyncError = false;
      Future<void> failing(MHapticType _) =>
          asyncError ? Future<void>.error(error) : throw error;

      await tester.pumpWidget(
        MuiTestApp(
          hapticsDriver: failing,
          home: MScaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (_, setState) => MSwitch(
                  value: value,
                  onChanged: (next) => setState(() => value = next),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(MSwitch));
      await tester.pumpAndSettle();
      expect(value, isTrue);

      asyncError = true;
      error = MissingPluginException('missing');
      await tester.tap(find.byType(MSwitch));
      await tester.pumpAndSettle();
      expect(value, isFalse);
    });

    testWidgets(
      'defaultMuiHapticsDriver falls back to Flutter HapticFeedback',
      (tester) async {
        final calls = <MethodCall>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            calls.add(call);
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tester.runAsync(
          () => defaultMuiHapticsDriver(MHapticType.success),
        );
        expect(calls.single.method, 'HapticFeedback.vibrate');
        expect(
          calls.single.arguments,
          'HapticFeedbackType.successNotification',
        );
      },
    );
  });

  group('representative control integration', () {
    testWidgets(
      'MSwitch emits toggleOn/toggleOff and MSlider emits discrete ticks',
      (tester) async {
        final events = <MHapticType>[];
        var on = false;
        var slider = 0.0;
        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: MScaffold(
              body: StatefulBuilder(
                builder: (_, setState) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MSwitch(
                      value: on,
                      onChanged: (v) => setState(() => on = v),
                    ),
                    SizedBox(
                      width: 240,
                      child: MSlider(
                        value: slider,
                        divisions: 4,
                        onChanged: (v) => setState(() => slider = v),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byType(MSwitch));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(MSwitch));
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(MSlider));
        await tester.tapAt(rect.center);
        await tester.pump();
        final drag = await tester.startGesture(rect.center);
        await drag.moveTo(Offset(rect.right - 2, rect.center.dy));
        await tester.pump();
        // Staying pinned at max does not emit extra ticks.
        await drag.moveTo(Offset(rect.right + 40, rect.center.dy));
        await tester.pump();
        await drag.up();
        await tester.pump();

        expect(slider, 1.0);
        expect(events, [
          MHapticType.toggleOn,
          MHapticType.toggleOff,
          MHapticType.tick,
          MHapticType.tick,
        ]);
      },
    );
  });
}
