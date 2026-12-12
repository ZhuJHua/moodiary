import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

class FakePort implements VideoPlaybackPort {
  FakePort({this.failInitialize = false});

  final bool failInitialize;
  final _ctl = StreamController<VideoPortSnapshot>.broadcast();
  final calls = <String>[];

  VideoPortSnapshot _snap = .empty;
  bool disposed = false;

  @override
  Stream<VideoPortSnapshot> get snapshots => _ctl.stream;

  @override
  VideoPortSnapshot get snapshot => _snap;

  void emit(VideoPortSnapshot s) {
    _snap = s;
    if (!_ctl.isClosed) _ctl.add(s);
  }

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
  }) => emit(
    VideoPortSnapshot(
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
    ),
  );

  @override
  Future<void> initialize() async {
    calls.add('initialize');
    if (failInitialize) throw StateError('boom');
  }

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> seekTo(Duration position) async =>
      calls.add('seekTo:${position.inMilliseconds}');

  @override
  Future<void> setVolume(double volume) async => calls.add('setVolume:$volume');

  @override
  Future<void> setPlaybackSpeed(double speed) async =>
      calls.add('setSpeed:$speed');

  @override
  Future<void> setLooping(bool looping) async =>
      calls.add('setLooping:$looping');

  @override
  Future<void> dispose() async {
    disposed = true;
    await _ctl.close();
  }
}

void main() {
  test('video source paths preserve local paths and network URIs', () {
    for (final path in ['video.mp4', '/tmp/video.mp4', 'http-video.mp4']) {
      expect((VideoSource.fromPath(path) as VideoFileSource).path, path);
    }
    for (final path in [
      'http://example.com/video.mp4',
      'https://example.com/video.mp4',
    ]) {
      expect(
        (VideoSource.fromPath(path) as VideoNetworkSource).uri,
        Uri.parse(path),
      );
    }
  });
  late List<FakePort> ports;
  MVideoPlaybackController? c;

  MVideoPlaybackController build({
    bool autoPlay = false,
    bool failInitialize = false,
    double? initialAspect,
  }) {
    ports = <FakePort>[];
    return c = MVideoPlaybackController(
      source: const .file('/tmp/a.mp4'),
      autoPlay: autoPlay,
      initialAspect: initialAspect,
      portFactory: (_) {
        final p = FakePort(failInitialize: failInitialize);
        ports.add(p);
        return p;
      },
    );
  }

  setUp(VideoPlaybackArbiter.resetForTest);
  tearDown(() {
    c?.dispose();
    c = null;
  });

  group('初始化', () {
    testWidgets('就绪未播是 Ready，不是 Paused —— 两者在平台 value 上同形', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready();
      await tester.pump();
      expect(ctl.state.value, isA<VideoReady>());
    });

    testWidgets('autoPlay 就绪即播，且回声窗口内不许被旧快照打回', (tester) async {
      final ctl = build(autoPlay: true);
      await ctl.initialize();
      ports.first.ready();
      await tester.pump();
      expect(ports.first.calls, contains('play'));
      expect(
        ctl.state.value,
        isA<VideoPlaying>(),
        reason: '命令已发、平台未回声的窗口内必须屏蔽 isPlaying=false，否则播放键会闪一下',
      );

      ports.first.ready(playing: true);
      await tester.pump();
      expect(ctl.state.value, isA<VideoPlaying>());
    });

    testWidgets('initialize 抛错进 Error，且可重试', (tester) async {
      final ctl = build(failInitialize: true);
      await ctl.initialize();
      await tester.pump();
      final s = ctl.state.value;
      expect(s, isA<VideoError>());
      expect((s as VideoError).kind, VideoErrorKind.initialize);
      expect(s.canRetry, isTrue);
    });

    testWidgets('看门狗超时兜住「既不回快照也不报错」的初始化', (tester) async {
      final ctl = build();
      await ctl.initialize();
      expect(ctl.state.value, isA<VideoInitializing>());
      await tester.pump(const Duration(seconds: 13));
      expect(ctl.state.value, isA<VideoError>());
    });
  });

  group('几何', () {
    testWidgets('封面给的初始比例让首帧就有正确朝向，不必等 initialized', (tester) async {
      final ctl = build(initialAspect: 9 / 16);
      expect(ctl.geometry.value.naturalAspect, closeTo(9 / 16, 0.001));
      expect(ctl.geometry.value.isPortrait, isTrue);
    });

    testWidgets('rotation 90 要交换宽高 —— 这正是 value.aspectRatio 不做的修正', (
      tester,
    ) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(width: 1920, height: 1080, rotation: 90);
      await tester.pump();
      expect(ctl.geometry.value.naturalAspect, closeTo(1080 / 1920, 0.001));
      expect(ctl.geometry.value.isPortrait, isTrue);
    });
  });

  group('拖动不回弹', () {
    testWidgets('scrub 期间画的是目标位，落库前平台位置被屏蔽', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(position: const Duration(seconds: 5));
      await tester.pump();

      ctl.beginScrub(const Duration(seconds: 40));
      expect(ctl.state.value, isA<VideoSeeking>());
      expect(ctl.progress.value.position, const Duration(seconds: 40));
      expect(ctl.progress.value.draft, isTrue);

      ports.first.ready(position: const Duration(seconds: 5));
      await tester.pump();
      expect(ctl.progress.value.position, const Duration(seconds: 40));
    });

    testWidgets(
      '一次拖动发三次 state 通知（begin + endScrub + settle），不随 updateScrub 刷屏',
      (tester) async {
        final ctl = build();
        await ctl.initialize();
        ports.first.ready(position: const Duration(seconds: 5));
        await tester.pump();

        var notifications = 0;
        void count() => notifications += 1;
        ctl.state.addListener(count);

        ctl.beginScrub(const Duration(seconds: 10));
        expect(
          ctl.state.value,
          const VideoSeeking(
            target: Duration(seconds: 10),
            resumeIntent: false,
            scrubbing: true,
          ),
        );
        for (var i = 10; i < 40; i += 2) {
          ctl.updateScrub(Duration(seconds: i));
        }
        await ctl.endScrub(const Duration(seconds: 40));
        expect(
          ctl.state.value,
          const VideoSeeking(
            target: Duration(seconds: 40),
            resumeIntent: false,
            scrubbing: false,
          ),
        );
        ports.first.ready(position: const Duration(seconds: 40));
        await tester.pump();

        ctl.state.removeListener(count);
        expect(notifications, 3);
      },
    );

    testWidgets('平台位置追上目标即落定，回到拖动前的意图', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(position: const Duration(seconds: 5), playing: true);
      await tester.pump();
      expect(ctl.state.value, isA<VideoPlaying>());

      ctl.beginScrub(const Duration(seconds: 30));
      await ctl.endScrub(const Duration(seconds: 30));
      ports.first.ready(position: const Duration(seconds: 30), playing: true);
      await tester.pump();
      expect(ctl.state.value, isA<VideoPlaying>());
      expect(ctl.progress.value.draft, isFalse);
    });

    testWidgets('平台迟迟不追上时，600ms 兜底放开跟随', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(position: .zero);
      await tester.pump();

      await ctl.seekTo(const Duration(seconds: 30));
      expect(ctl.state.value, isA<VideoSeeking>());
      await tester.pump(const Duration(milliseconds: 700));
      expect(ctl.state.value, isNot(isA<VideoSeeking>()));
    });

    testWidgets('时长未知时不许 seek', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(duration: .zero);
      await tester.pump();
      expect(ctl.progress.value.canSeek, isFalse);
      expect(ctl.progress.value.fraction, isNull);

      await ctl.seekTo(const Duration(seconds: 10));
      expect(ctl.state.value, isNot(isA<VideoSeeking>()));
      expect(ports.first.calls.where((e) => e.startsWith('seekTo')), isEmpty);
    });
  });

  group('缓冲抖动', () {
    testWidgets('短于 250ms 的 isBuffering 不进 Buffering 态', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(playing: true);
      await tester.pump();

      ports.first.ready(playing: true, buffering: true);
      await tester.pump(const Duration(milliseconds: 150));
      ports.first.ready(playing: true, buffering: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(ctl.state.value, isA<VideoPlaying>());
    });

    testWidgets('持续 250ms 才进 Buffering，并记住恢复意图', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(playing: true);
      await tester.pump();

      ports.first.ready(playing: true, buffering: true);
      await tester.pump(const Duration(milliseconds: 300));
      final s = ctl.state.value;
      expect(s, isA<VideoBuffering>());
      expect((s as VideoBuffering).resumeIntent, isTrue);
      expect(s.isBusy, isTrue);
    });

    testWidgets('Seeking 期间不许显示 spinner', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(playing: true);
      await tester.pump();

      ctl.beginScrub(const Duration(seconds: 20));
      ports.first.ready(
        playing: false,
        buffering: true,
        position: const Duration(seconds: 5),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(ctl.state.value, isA<VideoSeeking>());
      expect(ctl.state.value.isBusy, isFalse);
    });
  });

  group('播完与外部转移', () {
    testWidgets('播完锁定 Completed，中途那帧 isPlaying=false 不会被误判成 Paused', (
      tester,
    ) async {
      final ctl = build(autoPlay: true);
      await ctl.initialize();
      ports.first.ready(playing: true, position: const Duration(seconds: 59));
      await tester.pump();

      ports.first.ready(
        playing: false,
        completed: true,
        position: const Duration(seconds: 60),
      );
      await tester.pump();
      expect(ctl.state.value, isA<VideoCompleted>());

      ports.first.ready(playing: false, position: const Duration(seconds: 60));
      await tester.pump();
      expect(ctl.state.value, isA<VideoCompleted>(), reason: '锁定后忽略后续噪声');
    });

    testWidgets('外部自行翻 isPlaying 也要接受（焦点丢失 / 回前台自动续播）', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(playing: true);
      await tester.pump();
      expect(ctl.state.value, isA<VideoPlaying>());

      ports.first.ready(playing: false, position: const Duration(seconds: 3));
      await tester.pump();
      expect(
        ctl.state.value,
        isA<VideoPaused>(),
        reason: '播过之后就是 Paused 而非 Ready',
      );
    });
  });

  group('错误与重试', () {
    testWidgets('平台错误擦掉 value，但 resumeFrom 要留住', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready(playing: true, position: const Duration(seconds: 12));
      await tester.pump();

      ports.first.ready(error: 'decoder died');
      await tester.pump();
      final s = ctl.state.value as VideoError;
      expect(s.kind, VideoErrorKind.playback);
      expect(s.resumeFrom, const Duration(seconds: 12));
    });

    testWidgets('retry 换新 port 实例并推进 generation', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready();
      await tester.pump();
      final gen1 = ctl.geometry.value.generation;

      ports.first.ready(error: 'decoder died');
      await tester.pump();
      await ctl.retry();
      await tester.pump();

      expect(ports, hasLength(2), reason: '同实例的第二个 initialized 会 assert，必须换新的');
      expect(ports.first.disposed, isTrue);
      ports.last.ready();
      await tester.pump();
      expect(ctl.geometry.value.generation, greaterThan(gen1));
    });
  });

  group('释放', () {
    testWidgets('dispose 后所有命令静默 no-op，不抛异常', (tester) async {
      final ctl = build();
      await ctl.initialize();
      ports.first.ready();
      await tester.pump();

      ctl.dispose();
      c = null;
      await tester.pump();

      await ctl.play();
      await ctl.pause();
      await ctl.seekTo(const Duration(seconds: 5));
      await ctl.setVolume(0.5);
      await ctl.retry();
      ctl.beginScrub(const Duration(seconds: 5));
      ctl.cancelScrub();
      expect(ports.first.disposed, isTrue);
    });
  });

  group('仲裁', () {
    testWidgets('第二个实例开播会把第一个顶成暂停', (tester) async {
      final first = build(autoPlay: true);
      await first.initialize();
      ports.first.ready(playing: true);
      await tester.pump();
      final firstPort = ports.first;
      expect(first.state.value, isA<VideoPlaying>());

      late FakePort secondPort;
      final second = MVideoPlaybackController(
        source: const .file('/tmp/b.mp4'),
        autoPlay: true,
        portFactory: (_) => secondPort = FakePort(),
      );
      await second.initialize();
      secondPort.ready();
      await tester.pump();

      expect(firstPort.calls, contains('pause'));
      second.dispose();
    });
  });

  group('竞态与参数同步', () {
    testWidgets('_onInitialized 会同步用户预设的播放倍速', (tester) async {
      final ctl = build();
      await ctl.setSpeed(1.5);
      await ctl.initialize();
      ports.first.ready();
      await tester.pump();
      expect(ports.first.calls, contains('setSpeed:1.5'));
    });

    testWidgets(
      'VideoCompleted 上 play() 等待 seek 期间若被 pause/error/dispose 中断则不再起播',
      (tester) async {
        for (final interrupt in ['pause', 'error', 'dispose']) {
          final seekGate = Completer<void>();
          late _DelayedSeekPort port;
          final ctl = MVideoPlaybackController(
            source: const .file('/tmp/c.mp4'),
            autoPlay: true,
            portFactory: (_) => port = _DelayedSeekPort(seekGate),
          );
          await ctl.initialize();
          port.ready(playing: true, position: const Duration(seconds: 59));
          await tester.pump();
          port.ready(
            playing: false,
            completed: true,
            position: const Duration(seconds: 60),
          );
          await tester.pump();
          expect(ctl.state.value, isA<VideoCompleted>());
          port.calls.clear();

          final playFuture = ctl.play();
          await tester.pump();

          switch (interrupt) {
            case 'pause':
              await ctl.pause();
            case 'error':
              port.ready(error: 'seek boom');
            case 'dispose':
              ctl.dispose();
          }
          seekGate.complete();
          await playFuture;
          await tester.pump();

          expect(port.calls, isNot(contains('play')), reason: interrupt);
          if (interrupt == 'error') {
            expect(ctl.state.value, isA<VideoError>());
          }
          if (interrupt != 'dispose') {
            ctl.dispose();
          }
        }
      },
    );

    testWidgets(
      'stale playing seek-completion snapshot on paused video does not pause newly active video',
      (tester) async {
        final a = build(autoPlay: true);
        final b = build(autoPlay: true);
        addTearDown(() {
          a.dispose();
          b.dispose();
        });

        await a.initialize();
        ports[0].ready(playing: true, position: const Duration(seconds: 5));
        await tester.pump();
        expect(a.state.value, isA<VideoPlaying>());

        // Start a seek on A while it is playing.
        unawaited(a.seekTo(const Duration(seconds: 20)));
        await tester.pump();
        expect(a.state.value, isA<VideoSeeking>());

        // Start B; arbiter pauses A while A's seek is still in flight.
        await b.initialize();
        ports[1].ready(playing: true, position: const Duration(seconds: 1));
        await tester.pump();
        expect(b.state.value, isA<VideoPlaying>());
        expect(ports[0].calls, contains('pause'));
        ports[1].calls.clear();

        // A delivers a stale seek-completion snapshot with isPlaying: true
        // before acknowledging pause.
        ports[0].ready(playing: true, position: const Duration(seconds: 20));
        await tester.pump();

        expect(a.state.value, isA<VideoPaused>());
        expect(b.state.value, isA<VideoPlaying>());
        expect(ports[1].calls, isNot(contains('pause')));
      },
    );

    testWidgets(
      'optimistic false snapshot during in-flight pause does not clear pause protection',
      (tester) async {
        final pauseGate = Completer<void>();
        late _OptimisticPausePort portA;
        final a = MVideoPlaybackController(
          source: const .file('/tmp/a.mp4'),
          autoPlay: true,
          portFactory: (_) => portA = _OptimisticPausePort(pauseGate),
        );
        final b = build(autoPlay: true);
        addTearDown(() {
          a.dispose();
          b.dispose();
        });

        await a.initialize();
        portA.ready(playing: true, position: const Duration(seconds: 5));
        await tester.pump();
        expect(a.state.value, isA<VideoPlaying>());

        await b.initialize();
        ports.first.ready(playing: true, position: const Duration(seconds: 1));
        await tester.pump();
        expect(b.state.value, isA<VideoPlaying>());
        ports.first.calls.clear();

        // While portA.pause() is still awaiting native completion (after emitting
        // an optimistic isPlaying: false snapshot), a stale native isPlaying: true
        // snapshot arrives and must not reclaim arbitration or pause B.
        portA.ready(playing: true, position: const Duration(seconds: 6));
        await tester.pump();
        expect(b.state.value, isA<VideoPlaying>());
        expect(ports.first.calls, isNot(contains('pause')));

        pauseGate.complete();
        await tester.pump();
      },
    );
  });
}

class _OptimisticPausePort extends FakePort {
  _OptimisticPausePort(this.gate);

  final Completer<void> gate;

  @override
  Future<void> pause() async {
    calls.add('pause');
    ready(playing: false, position: snapshot.position);
    await gate.future;
  }
}

class _DelayedSeekPort extends FakePort {
  _DelayedSeekPort(this.gate);

  final Completer<void> gate;

  @override
  Future<void> seekTo(Duration position) async {
    calls.add('seekTo:${position.inMilliseconds}');
    await gate.future;
  }
}
