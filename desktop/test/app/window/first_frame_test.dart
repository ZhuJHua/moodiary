import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';

class _Frames extends Fake implements WidgetsBinding {
  _Frames(this.binding);

  final TestWidgetsFlutterBinding binding;
  final events = <String>[];
  final raster = Completer<void>();

  @override
  void allowFirstFrame() => events.add('allow');

  @override
  void scheduleForcedFrame() {
    expect(binding.framesEnabled, isFalse);
    binding.scheduleForcedFrame();
    expect(binding.hasScheduledFrame, isTrue);
    events.add('force');
  }

  @override
  Future<void> get waitUntilFirstFrameRasterized => raster.future;
}

void main() {
  for (final timeout in [false, true]) {
    testWidgets(
      'restore outside build, force hidden frame and reveal once (timeout: $timeout)',
      (tester) async {
        final binding = tester.binding;
        final frames = _Frames(binding);
        addTearDown(
          () =>
              binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
        );
        await tester.pumpWidget(
          Builder(
            builder: (context) {
              unawaited(
                presentDesktopWindow(
                  binding: frames,
                  restoreBounds: () {
                    expect(binding.schedulerPhase, SchedulerPhase.idle);
                    frames.events.add('bounds');
                  },
                  show: () => frames.events.add('show'),
                ),
              );
              expect(frames.events, isEmpty);
              return const SizedBox.shrink();
            },
          ),
        );
        binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.idle();
        expect(frames.events, ['bounds', 'allow', 'force']);
        if (timeout) {
          await tester.pump(const Duration(seconds: 3));
          expect(frames.events.last, 'show');
        }
        frames.raster.complete();
        await tester.idle();
        expect(frames.events, ['bounds', 'allow', 'force', 'show']);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
      },
    );
  }
}
