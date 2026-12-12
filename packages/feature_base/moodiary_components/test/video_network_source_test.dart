import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';

import 'support/pump.dart';

class _VideoPort implements VideoPlaybackPort {
  final initialized = Completer<void>();
  final speeds = <double>[];
  bool playing = false;
  final events = StreamController<VideoPortSnapshot>.broadcast();
  @override
  Stream<VideoPortSnapshot> get snapshots => events.stream;
  @override
  VideoPortSnapshot get snapshot => VideoPortSnapshot(
    isInitialized: true,
    isPlaying: playing,
    isBuffering: false,
    isCompleted: false,
    position: Duration.zero,
    duration: const Duration(seconds: 10),
    width: 200,
    height: 100,
    rotationDegrees: 0,
    errorMessage: null,
  );
  @override
  Future<void> initialize() => initialized.future;
  @override
  Future<void> play() async {
    playing = true;
    events.add(snapshot);
  }

  @override
  Future<void> pause() async {}
  @override
  Future<void> seekTo(Duration position) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setPlaybackSpeed(double speed) async => speeds.add(speed);
  @override
  Future<void> setLooping(bool looping) async {}
  @override
  Future<void> dispose() => events.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('video fullscreen closes back to the launching page', (
    tester,
  ) async {
    final port = _VideoPort()..initialized.complete();
    await tester.pumpWidget(muiTestApp(const Text('home')));
    final navigator = Navigator.of(tester.element(find.text('home')));
    unawaited(
      navigator.push(MPageRoute<void>(builder: (_) => const Text('detail'))),
    );
    await tester.pumpAndSettle();
    final closed = MVideoPlayerPage.show(
      tester.element(find.text('detail')),
      videoPath: 'https://example.com/v.mp4',
      portFactory: (_) => port,
      ambientPorts: const {},
      surfaceBuilder: (_) => const SizedBox(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.x));
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.physicalSize = tester.view.physicalSize.flipped;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(MVideoPlayerPage), findsNothing);
    expect(find.text('detail'), findsOneWidget);
    await closed;
  });
  testWidgets(
    'fullscreen controls intercept holds while the video surface boosts playback',
    (tester) async {
      final port = _VideoPort()..initialized.complete();
      await tester.pumpWidget(
        muiTestApp(
          MVideoPlayerPage(
            videoPath: 'https://example.com/v.mp4',
            portFactory: (_) => port,
            ambientPorts: const {},
            surfaceBuilder: (_) => const SizedBox(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      port.speeds.clear();
      final close = find.byIcon(LucideIcons.x);
      await tester.longPress(close);
      await tester.pump();
      expect(port.speeds, isEmpty);
      expect(close, findsOneWidget);
      await tester.longPressAt(const Offset(200, 150));
      await tester.pump();
      expect(port.speeds, [2.0, 1.0]);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
  testWidgets('video page opens an uppercase URL scheme as a network source', (
    tester,
  ) async {
    final port = _VideoPort();
    VideoSource? source;
    await tester.pumpWidget(
      muiTestApp(
        const MVideoPlayerPage(
          videoPath: 'HTTPS://example.com/video.mp4?token=test',
        ),
        overrides: [
          videoPlayerPortFactoryProvider.overrideWithValue((value) {
            source = value;
            return port;
          }),
          videoAmbientPortFactoryProvider.overrideWithValue(() => const {}),
          videoSurfaceBuilderProvider.overrideWithValue(
            (_) => const SizedBox(),
          ),
        ],
      ),
    );
    port.initialized.complete();
    await tester.pump();
    expect(
      source,
      isA<VideoNetworkSource>().having(
        (value) => value.uri,
        'uri',
        Uri.parse('https://example.com/video.mp4?token=test'),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
