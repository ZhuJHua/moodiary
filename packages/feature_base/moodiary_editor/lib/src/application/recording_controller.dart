import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:record/record.dart';

enum RecordingPhase { idle, starting, recording, paused, finishing, denied }

enum RecordingPause { user, interruption, background, capture }

typedef RecordingFile = ({String fileName, DateTime startedAt});

class RecordingController extends ChangeNotifier {
  RecordingController({
    AudioRecorder Function()? createRecorder,
    String Function(String)? filePath,
  }) : _createRecorder = createRecorder ?? AudioRecorder.new,
       _filePath = filePath ?? ((name) => AppFiles.getRealPath('audio', name));

  final AudioRecorder Function() _createRecorder;
  final String Function(String) _filePath;
  AudioRecorder? _recorder;
  StreamSubscription<RecordState>? _states;
  StreamSubscription<Amplitude>? _levels;
  String? _path;
  late RecordingFile _file;
  bool _disposed = false;

  RecordingPhase _phase = .idle;
  RecordingPhase get phase => _phase;
  RecordingPause? _reason;
  RecordingPause? get reason => _reason;
  bool get active => _phase != .idle && _phase != .denied;

  /// The system ended the take, so it can be kept but not resumed.
  bool get stopped => _stopped && _phase == .paused;
  bool _stopped = false;
  bool get canResume => _phase == .paused && !_stopped;

  /// The take is discarded but its file waits for [undoDiscard].
  bool get discarded => _discarded;
  bool _discarded = false;

  final _watch = Stopwatch();
  Duration get elapsed => _watch.elapsed;
  final _seconds = ValueNotifier(0);
  ValueListenable<int> get seconds => _seconds;
  final _samples = ValueNotifier(0);
  ValueListenable<int> get samples => _samples;
  static const sampleInterval = Duration(milliseconds: 40);
  static const _capacity = 256;
  final _buffer = List<double>.filled(_capacity, 0);
  int get sampleCount => min(_capacity, _samples.value);
  double sample(int age) => _buffer[(_samples.value - 1 - age) % _capacity];

  // One operation at a time, so each sees the phase the last one left.
  Future<void> _tail = Future.value();
  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.catchError((_) {});
    return next;
  }

  void _set(RecordingPhase phase, [RecordingPause? reason]) {
    if (_disposed) return;
    phase == .recording ? _watch.start() : _watch.stop();
    _phase = phase;
    _reason = reason;
    notifyListeners();
  }

  Future<void> start({
    bool request = true,
    Future<void> Function()? beforeStart,
  }) async {
    if (active) return;
    _watch.reset();
    _seconds.value = 0;
    _samples.value = 0;
    _discarded = false;
    _set(.starting);
    await _enqueue(() async {
      try {
        await _release();
        final recorder = _recorder = _createRecorder();
        if (!await recorder.hasPermission(request: request)) {
          await _release();
          _set(.denied);
          return;
        }
        await beforeStart?.call();
        _file = (fileName: 'audio-${uuidV7()}.m4a', startedAt: DateTime.now());
        MediaHolds.add(.audio, _file.fileName);
        final path = _path = _filePath(_file.fileName);
        _states = recorder.onStateChanged().listen(_stateChanged);
        await recorder.start(
          const RecordConfig(
            androidConfig: AndroidRecordConfig(useLegacy: true),
          ),
          path: path,
        );
        _levels = recorder.onAmplitudeChanged(sampleInterval).listen(_sample);
        _set(.recording);
      } catch (_) {
        await _release();
        _set(.idle);
        rethrow;
      }
    });
  }

  void _sample(Amplitude amp) {
    if (_phase != .recording) return;
    _seconds.value = elapsed.inSeconds;
    // Both native recorders report peak dBFS, with -160 for silence.
    final db = amp.current;
    // Compresses room noise below -33 dBFS.
    final level = !db.isFinite
        ? 0.0
        : switch (db) {
            <= -45 => 0.0,
            < -33 => (db + 45) * .01,
            < -30 => .12 + (db + 33) * .10,
            _ => min(1.0, .42 + (db + 30) * .029),
          };
    _buffer[_samples.value % _capacity] = level;
    _samples.value++;
  }

  void _stateChanged(RecordState state) {
    if (_phase != .recording && _phase != .paused) return;
    if (state == .stop) _stopped = true;
    if (state == .stop || state == .pause && _phase == .recording) {
      _set(.paused, .interruption);
    }
  }

  Future<void> pause(RecordingPause reason) => _enqueue(() async {
    if (_phase != .recording) return;
    _set(.paused, reason);
    await _recorder!.pause();
  });

  Future<void> resume({Future<void> Function()? beforeResume}) =>
      _enqueue(() async {
        if (!canResume) return;
        await beforeResume?.call();
        await _recorder!.resume();
        _set(.recording);
      });

  /// Hides the take until [undoDiscard] or [commitDiscard].
  Future<void> discard() async {
    await pause(.user);
    if (_phase != .paused) return;
    _discarded = true;
    _set(.idle);
  }

  void undoDiscard() {
    if (!_discarded) return;
    _discarded = false;
    _set(.paused, _stopped ? .interruption : .user);
  }

  Future<void> commitDiscard() => _enqueue(() async {
    if (!_discarded) return;
    _discarded = false;
    await _release();
    _set(.idle);
  });

  /// Hands the take to [accept]. If that throws, the take stays paused.
  Future<void> finish(Future<void> Function(RecordingFile) accept) {
    if (!active) return commitDiscard();
    return _enqueue(() async {
      if (_phase != .recording && _phase != .paused) return;
      _set(.finishing);
      try {
        if (!_stopped) await _recorder!.stop();
        _stopped = true;
        await accept(_file);
        _path = null;
      } catch (_) {
        _set(.paused, .user);
        rethrow;
      }
      await _release();
      _set(.idle);
    });
  }

  // Deletes the file too, unless finish has handed it over.
  Future<void> _release() async {
    await _states?.cancel();
    await _levels?.cancel();
    await _recorder?.dispose();
    _states = null;
    _levels = null;
    _recorder = null;
    _stopped = false;
    final path = _path;
    _path = null;
    if (path != null) await AppFiles.deleteFile(path);
  }

  @override
  void dispose() {
    _disposed = true;
    _phase = .idle;
    _watch.stop();
    _enqueue(_release).ignore();
    _seconds.dispose();
    _samples.dispose();
    super.dispose();
  }
}
