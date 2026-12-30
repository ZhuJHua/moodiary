import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:record/record.dart';

enum RecordingPhase { idle, starting, recording, paused, finishing, denied }

enum RecordingPause { user, interruption, background, capture }

typedef RecordingFile = ({
  String fileName,
  String path,
  DateTime startedAt,
  Duration duration,
});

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
  late String _name;
  late DateTime _startedAt;
  bool _stopped = false;
  bool _disposed = false;
  @visibleForTesting
  Future<void> get settled => _tail;
  bool _pausing = false;
  bool _resuming = false;
  Future<void> _tail = Future.value();
  Future<void>? _finish;
  Object? _discard;
  Object? get pendingDiscard => _discard;

  RecordingPhase _phase = .idle;
  RecordingPhase get phase => _phase;
  RecordingPause? _reason;
  RecordingPause? get reason => _reason;
  bool get active => _phase != .idle && _phase != .denied;
  bool get canResume => _phase == .paused && !_stopped;
  bool get stopped => _phase == .paused && _stopped;
  final _watch = Stopwatch();
  Duration get elapsed => _watch.elapsed;
  Timer? _timer;
  final _seconds = ValueNotifier(0);
  ValueListenable<int> get seconds => _seconds;
  final _samples = ValueNotifier(0);
  ValueListenable<int> get samples => _samples;
  static const sampleInterval = Duration(milliseconds: 40);
  static const _capacity = 256;
  late final _buffer = List<double>.filled(_capacity, 0);
  int get sampleCount => min(_capacity, _samples.value);
  double sample(int age) => _buffer[(_samples.value - 1 - age) % _capacity];

  // Native operations cannot overlap, including cancellation during a start.
  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.catchError((Object error, StackTrace stack) {
      logger.e('Recording failed', error: error, stackTrace: stack);
    });
    return next;
  }

  void _tick() {
    if (_disposed) return;
    _seconds.value = elapsed.inSeconds;
    if (_watch.isRunning) {
      _timer = Timer(
        Duration(milliseconds: 1000 - elapsed.inMilliseconds % 1000),
        _tick,
      );
    }
  }

  void _set(RecordingPhase phase, [RecordingPause? reason]) {
    _timer?.cancel();
    if (phase == .recording) {
      _watch.start();
    } else {
      _watch.stop();
    }
    _phase = phase;
    _reason = reason;
    if (!_disposed) {
      _tick();
      notifyListeners();
    }
  }

  Future<void> start({
    bool request = true,
    Future<void> Function()? beforeStart,
  }) {
    if (_disposed || active || _finish != null) return Future.value();
    _discard = null;
    _watch.reset();
    _samples.value = 0;
    _set(.starting);
    return _enqueue(() async {
      try {
        if (_recorder != null || _path != null) await _release();
        if (_disposed || _phase != .starting) return;
        final recorder = _recorder = _createRecorder();
        final granted = await recorder.hasPermission(request: request);
        if (_disposed || _phase != .starting) return;
        if (!granted) {
          await _release();
          if (_phase == .starting) _set(.denied);
          return;
        }
        await beforeStart?.call();
        if (_disposed || _phase != .starting) return;
        _name = 'audio-${uuidV7()}.m4a';
        final path = _path = _filePath(_name);
        MediaHolds.add(.audio, _name);
        _states = recorder.onStateChanged().listen(
          _stateChanged,
          onError: (Object _) => _stateChanged(.pause),
        );
        _startedAt = DateTime.now();
        await recorder.start(
          const RecordConfig(
            androidConfig: AndroidRecordConfig(useLegacy: true),
          ),
          path: path,
        );
        if (_disposed || _phase == .finishing) return;
        _levels = recorder
            .onAmplitudeChanged(sampleInterval)
            .listen(_sample, onError: (Object _) {});
        if (_phase == .starting) _set(.recording);
      } catch (_) {
        await _release();
        if (_phase != .finishing) _set(.idle);
        rethrow;
      }
    });
  }

  void _sample(Amplitude amp) {
    if (_disposed || _phase != .recording) return;
    // Both native recorders report peak dBFS, with -160 for silence.
    final db = amp.current;
    // Compress room noise below -33 dBFS without normalizing against past peaks.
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
    if (_disposed || _path == null || state == .record) return;
    if (state == .stop) _stopped = true;
    if (_phase == .finishing) return;
    if (_phase == .recording ||
        _phase == .starting ||
        _resuming ||
        (_phase == .paused && _stopped)) {
      _resuming = false;
      _set(.paused, .interruption);
    }
  }

  Future<void> pause(RecordingPause reason) {
    if (_disposed || !active || _phase == .finishing) return Future.value();
    return _enqueue(() => _pause(reason));
  }

  Future<void> _pause(RecordingPause reason) async {
    if (_disposed || _phase != .recording) return;
    _pausing = true;
    _set(.paused, reason);
    try {
      await _recorder!.pause();
    } catch (_) {
      if (!_disposed && _phase == .paused && !_stopped) _set(.recording);
      rethrow;
    } finally {
      _pausing = false;
    }
  }

  Future<void> resume({Future<void> Function()? beforeResume}) {
    if (_disposed || !canResume || _pausing || _resuming || _discard != null) {
      return Future.value();
    }
    _resuming = true;
    return _enqueue(() async {
      try {
        await beforeResume?.call();
        if (!_disposed && canResume && _resuming) {
          await _recorder!.resume();
          if (!_disposed && canResume && _resuming) _set(.recording);
        }
      } finally {
        _resuming = false;
      }
    });
  }

  Future<Object?> discard() async {
    if (_disposed ||
        _discard != null ||
        !(_phase == .recording || _phase == .paused)) {
      return null;
    }
    final token = _discard = Object();
    try {
      await pause(.user);
      if (_disposed || _phase != .paused || _discard != token) return null;
      _set(.idle);
      return token;
    } catch (_) {
      _discard = null;
      rethrow;
    }
  }

  bool undoDiscard(Object token) {
    if (_disposed || _discard != token || _phase != .idle) return false;
    _discard = null;
    _set(.paused, _stopped ? .interruption : .user);
    return true;
  }

  Future<void> commitDiscard(Object token) {
    if (_discard != token) return Future.value();
    return cancel();
  }

  Future<void> cancel() => _end(null);

  /// A failed handoff keeps the stopped take for retry or explicit discard.
  Future<void> finish(Future<bool> Function(RecordingFile) accept) =>
      _end(accept);

  Future<void> _end(Future<bool> Function(RecordingFile)? accept) {
    if (_finish case final pending?) return pending;
    if (_disposed) return Future.value();
    if (_phase == .idle || _phase == .denied) {
      if (_discard == null && _phase == .idle) return Future.value();
      _discard = null;
      final release = _enqueue(() => _release());
      _set(.idle);
      return release;
    }
    final save = accept != null && _discard == null;
    _discard = null;
    final finish = _finish = _enqueue(() async {
      var retry = false;
      try {
        final path = _path;
        if (!save || path == null) return;
        if (!_stopped) {
          try {
            await _recorder!.stop();
          } catch (error, stack) {
            logger.e('Recording stop failed', error: error, stackTrace: stack);
          }
          // Native cancel can delete a usable take even after stop failed.
          _stopped = true;
        }
        await _closeRecorder();
        final file = File(path);
        retry = true;
        if (!await file.exists() || await file.length() == 0) {
          retry = false;
          throw StateError('Empty recording');
        }
        if (_disposed) return;
        final accepted = await accept((
          fileName: _name,
          path: path,
          startedAt: _startedAt,
          duration: elapsed,
        ));
        if (!accepted) throw StateError('Recording was not accepted');
        retry = false;
        _path = null;
      } finally {
        if (!retry) await _release();
        _finish = null;
        _set(retry ? .paused : .idle, retry ? .user : null);
      }
    });
    _set(.finishing);
    return finish;
  }

  Future<void> _clean(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stack) {
      logger.e('Recording cleanup failed', error: error, stackTrace: stack);
    }
  }

  Future<void> _closeRecorder() async {
    final recorder = _recorder;
    _recorder = null;
    final states = _states;
    final levels = _levels;
    _states = null;
    _levels = null;
    if (states != null) await _clean(states.cancel);
    if (levels != null) await _clean(levels.cancel);
    if (recorder != null) {
      if (!_stopped && _path != null) await _clean(recorder.cancel);
      await _clean(recorder.dispose);
    }
  }

  Future<void> _release({bool keep = false}) async {
    await _closeRecorder();
    final path = _path;
    _path = null;
    _stopped = false;
    if (!keep && path != null) {
      await _clean(() => AppFiles.deleteFile(path));
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _watch.stop();
    _seconds.dispose();
    _samples.dispose();
    _enqueue(() => _release(keep: stopped && _discard == null)).ignore();
    super.dispose();
  }
}
