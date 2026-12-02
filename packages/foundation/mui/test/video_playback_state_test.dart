import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

class _FakePort implements VideoPlaybackPort {
  final _ctl = StreamController<VideoPortSnapshot>.broadcast();
  VideoPortSnapshot _snap = .empty;

  @override
  Stream<VideoPortSnapshot> get snapshots => _ctl.stream;

  @override
  VideoPortSnapshot get snapshot => _snap;

  void ready({
    Duration position = .zero,
    Duration duration = const Duration(seconds: 60),
    bool playing = false,
    bool buffering = false,
    bool completed = false,
    int width = 1920,
    int height = 1080,
    int rotation = 0,
    String? error,
  }) {
    _snap = VideoPortSnapshot(
      isInitialized: error == null,
      isPlaying: playing,
      isBuffering: buffering,
      isCompleted: completed,
      position: position,
      duration: duration,
      width: width,
      height: height,
      rotationDegrees: rotation,
      errorMessage: error,
    );
    if (!_ctl.isClosed) _ctl.add(_snap);
  }

  @override
  Future<void> initialize() async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seekTo(Duration position) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setPlaybackSpeed(double speed) async {}
  @override
  Future<void> setLooping(bool looping) async {}
  @override
  Future<void> dispose() => _ctl.close();
}

void _expectEqual(Object a, Object b) {
  expect(a, equals(b));
  expect(b, equals(a));
  expect(a.hashCode, equals(b.hashCode));
}

void main() {
  group('VideoSource equality', () {
    test('VideoFileSource compares path by value', () {
      final path = String.fromCharCodes('/tmp/a.mp4'.codeUnits);
      final a = VideoFileSource(path);
      final b = VideoFileSource(path);
      final c = VideoSource.file('$path.other');

      _expectEqual(a, b);
      expect(a, isNot(equals(c)));
    });

    test('VideoNetworkSource compares uri by value', () {
      final a = VideoNetworkSource(Uri.parse('https://example.com/a.mp4'));
      final b = VideoNetworkSource(Uri.parse('https://example.com/a.mp4'));
      final c = VideoNetworkSource(Uri.parse('https://example.com/b.mp4'));

      _expectEqual(a, b);
      expect(a, isNot(equals(c)));
      expect(
        a,
        isNot(equals(const VideoFileSource('https://example.com/a.mp4'))),
      );
    });
  });

  group('VideoPlaybackState equality', () {
    test('zero-field leaves compare equal across non-const instances', () {
      // ignore: prefer_const_constructors
      _expectEqual(VideoIdle(), const VideoIdle());
      // ignore: prefer_const_constructors
      _expectEqual(VideoReady(), const VideoReady());
      // ignore: prefer_const_constructors
      _expectEqual(VideoPlaying(), const VideoPlaying());
      // ignore: prefer_const_constructors
      _expectEqual(VideoPaused(), const VideoPaused());
      // ignore: prefer_const_constructors
      _expectEqual(VideoCompleted(), const VideoCompleted());
      // ignore: prefer_const_constructors
      _expectEqual(VideoDisposed(), const VideoDisposed());

      final distinct = <VideoPlaybackState>[
        const VideoIdle(),
        const VideoReady(),
        const VideoPlaying(),
        const VideoPaused(),
        const VideoCompleted(),
        const VideoDisposed(),
      ];
      for (var i = 0; i < distinct.length; i++) {
        for (var j = i + 1; j < distinct.length; j++) {
          expect(distinct[i], isNot(equals(distinct[j])));
        }
      }
    });

    test('VideoInitializing compares attempt', () {
      final attempt = int.parse('2');
      _expectEqual(
        VideoInitializing(attempt: attempt),
        VideoInitializing(attempt: attempt),
      );
      expect(
        VideoInitializing(attempt: attempt),
        isNot(equals(const VideoInitializing(attempt: 3))),
      );
    });

    test('VideoBuffering compares resumeIntent', () {
      final flag = int.parse('1') == 1;
      _expectEqual(
        VideoBuffering(resumeIntent: flag),
        VideoBuffering(resumeIntent: flag),
      );
      expect(
        VideoBuffering(resumeIntent: flag),
        isNot(equals(const VideoBuffering(resumeIntent: false))),
      );
    });

    test('VideoSeeking compares target, resumeIntent, and scrubbing', () {
      final sec = int.parse('10');
      final base = VideoSeeking(
        target: Duration(seconds: sec),
        resumeIntent: true,
        scrubbing: false,
      );
      _expectEqual(
        base,
        VideoSeeking(
          target: Duration(seconds: sec),
          resumeIntent: true,
          scrubbing: false,
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoSeeking(
              target: Duration(seconds: 11),
              resumeIntent: true,
              scrubbing: false,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoSeeking(
              target: Duration(seconds: 10),
              resumeIntent: false,
              scrubbing: false,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoSeeking(
              target: Duration(seconds: 10),
              resumeIntent: true,
              scrubbing: true,
            ),
          ),
        ),
      );
    });

    test('VideoError compares all fields', () {
      final sec = int.parse('5');
      final base = VideoError(
        kind: VideoErrorKind.playback,
        message: 'decoder failed',
        resumeFrom: Duration(seconds: sec),
        canRetry: true,
        attempt: 1,
      );
      _expectEqual(
        base,
        VideoError(
          kind: VideoErrorKind.playback,
          message: 'decoder failed',
          resumeFrom: Duration(seconds: sec),
          canRetry: true,
          attempt: 1,
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoError(
              kind: VideoErrorKind.initialize,
              message: 'decoder failed',
              resumeFrom: Duration(seconds: 5),
              canRetry: true,
              attempt: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoError(
              kind: VideoErrorKind.playback,
              message: 'other',
              resumeFrom: Duration(seconds: 5),
              canRetry: true,
              attempt: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoError(
              kind: VideoErrorKind.playback,
              message: 'decoder failed',
              resumeFrom: Duration(seconds: 6),
              canRetry: true,
              attempt: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoError(
              kind: VideoErrorKind.playback,
              message: 'decoder failed',
              resumeFrom: Duration(seconds: 5),
              canRetry: false,
              attempt: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoError(
              kind: VideoErrorKind.playback,
              message: 'decoder failed',
              resumeFrom: Duration(seconds: 5),
              canRetry: true,
              attempt: 2,
            ),
          ),
        ),
      );
    });
  });

  group('VideoProgress, VideoGeometry, and VideoPlaybackSettings equality', () {
    test('VideoProgress compares position, duration, and draft', () {
      final sec = int.parse('12');
      final base = VideoProgress(
        position: Duration(seconds: sec),
        duration: const Duration(seconds: 60),
        draft: false,
      );
      _expectEqual(
        base,
        VideoProgress(
          position: Duration(seconds: sec),
          duration: const Duration(seconds: 60),
          draft: false,
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoProgress(
              position: Duration(seconds: 13),
              duration: Duration(seconds: 60),
              draft: false,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoProgress(
              position: Duration(seconds: 12),
              duration: Duration(seconds: 61),
              draft: false,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const VideoProgress(
              position: Duration(seconds: 12),
              duration: Duration(seconds: 60),
              draft: true,
            ),
          ),
        ),
      );
    });

    test('VideoGeometry compares generation and naturalAspect', () {
      final gen = int.parse('1');
      final base = VideoGeometry(generation: gen, naturalAspect: 16 / 9);
      _expectEqual(base, VideoGeometry(generation: gen, naturalAspect: 16 / 9));
      _expectEqual(
        VideoGeometry(generation: gen, naturalAspect: null),
        VideoGeometry(generation: gen, naturalAspect: null),
      );
      expect(
        base,
        isNot(
          equals(const VideoGeometry(generation: 2, naturalAspect: 16 / 9)),
        ),
      );
      expect(
        base,
        isNot(
          equals(const VideoGeometry(generation: 1, naturalAspect: 9 / 16)),
        ),
      );
      expect(
        base,
        isNot(equals(const VideoGeometry(generation: 1, naturalAspect: null))),
      );
    });

    test('VideoPlaybackSettings compares volume, speed, and looping', () {
      final vol = double.parse('0.5');
      final base = VideoPlaybackSettings(
        volume: vol,
        speed: 1.5,
        looping: false,
      );
      _expectEqual(
        base,
        VideoPlaybackSettings(volume: vol, speed: 1.5, looping: false),
      );
      expect(base, isNot(equals(base.copyWith(volume: 0.75))));
      expect(base, isNot(equals(base.copyWith(speed: 2.0))));
      expect(base, isNot(equals(base.copyWith(looping: true))));
    });
  });

  group('ValueNotifier and MVideoPlaybackController deduplication', () {
    setUp(VideoPlaybackArbiter.resetForTest);

    test('ValueNotifier suppresses identical state, progress, geometry, and settings', () {
      final stateNotifier = ValueNotifier<VideoPlaybackState>(
        const VideoInitializing(attempt: 1),
      );
      addTearDown(stateNotifier.dispose);
      var stateHits = 0;
      stateNotifier.addListener(() => stateHits += 1);

      stateNotifier.value = VideoInitializing(attempt: int.parse('1'));
      expect(stateHits, 0);
      stateNotifier.value = VideoInitializing(attempt: int.parse('2'));
      expect(stateHits, 1);

      final progressNotifier = ValueNotifier<VideoProgress>(VideoProgress.zero);
      addTearDown(progressNotifier.dispose);
      var progressHits = 0;
      progressNotifier.addListener(() => progressHits += 1);

      progressNotifier.value = VideoProgress(
        position: Duration(seconds: int.parse('0')),
        duration: Duration.zero,
        draft: false,
      );
      expect(progressHits, 0);
      progressNotifier.value = const VideoProgress(
        position: Duration(seconds: 1),
        duration: Duration.zero,
        draft: false,
      );
      expect(progressHits, 1);

      final geometryNotifier = ValueNotifier<VideoGeometry>(
        VideoGeometry.unknown,
      );
      addTearDown(geometryNotifier.dispose);
      var geometryHits = 0;
      geometryNotifier.addListener(() => geometryHits += 1);

      geometryNotifier.value = VideoGeometry(
        generation: int.parse('0'),
        naturalAspect: null,
      );
      expect(geometryHits, 0);
      geometryNotifier.value = const VideoGeometry(
        generation: 1,
        naturalAspect: null,
      );
      expect(geometryHits, 1);

      final settingsNotifier = ValueNotifier<VideoPlaybackSettings>(
        VideoPlaybackSettings.initial,
      );
      addTearDown(settingsNotifier.dispose);
      var settingsHits = 0;
      settingsNotifier.addListener(() => settingsHits += 1);

      settingsNotifier.value = VideoPlaybackSettings.initial.copyWith();
      expect(settingsHits, 0);
      settingsNotifier.value = VideoPlaybackSettings.initial.copyWith(
        looping: true,
      );
      expect(settingsHits, 1);
    });

    testWidgets(
      'identical snapshots do not re-notify controller listeners, single-field changes do',
      (tester) async {
        late _FakePort port;
        final ctl = MVideoPlaybackController(
          source: const VideoSource.file('/tmp/a.mp4'),
          autoPlay: false,
          portFactory: (_) => port = _FakePort(),
        );
        addTearDown(ctl.dispose);

        await ctl.initialize();
        port.ready(
          position: const Duration(seconds: 5),
          duration: const Duration(seconds: 60),
        );
        await tester.pump();

        var stateHits = 0;
        var progressHits = 0;
        var geometryHits = 0;
        var settingsHits = 0;
        ctl.state.addListener(() => stateHits += 1);
        ctl.progress.addListener(() => progressHits += 1);
        ctl.geometry.addListener(() => geometryHits += 1);
        ctl.settings.addListener(() => settingsHits += 1);

        // Emit identical snapshots repeatedly.
        for (var i = 0; i < 5; i++) {
          port.ready(
            position: const Duration(seconds: 5),
            duration: const Duration(seconds: 60),
          );
          await tester.pump();
        }
        expect(stateHits, 0);
        expect(progressHits, 0);
        expect(geometryHits, 0);

        // No-op settings calls should not notify.
        await ctl.setVolume(1.0);
        await ctl.setSpeed(1.0);
        await ctl.setLooping(false);
        expect(settingsHits, 0);

        // Single-field changes should each notify once.
        port.ready(
          position: const Duration(seconds: 6),
          duration: const Duration(seconds: 60),
        );
        await tester.pump();
        expect(progressHits, 1);

        port.ready(
          position: const Duration(seconds: 6),
          duration: const Duration(seconds: 65),
        );
        await tester.pump();
        expect(progressHits, 2);

        ctl.beginScrub(const Duration(seconds: 6));
        expect(progressHits, 3);
        expect(stateHits, 1);
        ctl.cancelScrub();
        expect(progressHits, 4);
        expect(stateHits, 2);

        port.ready(
          position: const Duration(seconds: 6),
          duration: const Duration(seconds: 65),
          width: 1080,
          height: 1920,
        );
        await tester.pump();
        expect(geometryHits, 1);

        await ctl.setVolume(0.5);
        expect(settingsHits, 1);
        await ctl.setSpeed(2.0);
        expect(settingsHits, 2);
        await ctl.setLooping(true);
        expect(settingsHits, 3);
      },
    );
  });
}
