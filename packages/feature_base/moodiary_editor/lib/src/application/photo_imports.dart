import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';

abstract interface class PhotoInsertion {
  void insert(PhotoAsset asset, String name);
  void dispose();
}

typedef PhotoSave = Future<String?> Function(PhotoAsset asset, PhotoFile file);

class PendingPhoto {
  PendingPhoto._(this.asset, this._batch) {
    if (asset case MobileSystemPhoto(:final file)) {
      _file = (
        path: file.path,
        mime: file.mimeType ?? 'application/octet-stream',
        name: file.name,
      );
    }
  }
  final PhotoAsset asset;
  final _Batch _batch;
  Timer? _delay;
  PhotoOperation<PhotoFile>? _operation;
  PhotoFile? _file;
  PhotoError? error;
  double? progress;
  bool visible = false;
  bool get cloud =>
      asset.isLocal == false ||
      asset.isLocal == null && progress != null && progress! < 1;
}

class _Batch {
  _Batch(this.library, this.insertion, this.save, this.remaining);
  final PhotoLibrary library;
  final PhotoInsertion insertion;
  final PhotoSave save;
  int remaining;
}

class PhotoImports extends ChangeNotifier {
  final _jobs = <PendingPhoto>[];
  Iterable<PendingPhoto> get visible => _jobs.where((job) => job.visible);
  bool get active => _jobs.isNotEmpty;
  int _running = 0, _omitted = 0;
  bool _saving = false, _disposed = false;
  Completer<int>? _leaving;

  void add(
    PhotoLibrary library,
    List<PhotoAsset> assets,
    PhotoInsertion insertion,
    PhotoSave save,
  ) {
    if (assets.isEmpty || _disposed || _leaving != null) {
      insertion.dispose();
      return;
    }
    final batch = _Batch(library, insertion, save, assets.length);
    for (final asset in assets) {
      final job = PendingPhoto._(asset, batch);
      _jobs.add(job);
      job._delay = Timer(const Duration(milliseconds: 300), () {
        job.visible = true;
        notifyListeners();
      });
    }
    _pump();
  }

  void retry(PendingPhoto job) {
    if (!_jobs.contains(job) || job.error == null) return;
    job.error = null;
    job.progress = null;
    _pump();
  }

  void remove(PendingPhoto job) {
    _remove(job);
    _pump();
  }

  void _remove(PendingPhoto job) {
    if (!_jobs.remove(job)) return;
    job._delay?.cancel();
    job._operation?.cancel().ignore();
    if (job._file case final file? when job.asset is! MobileSystemPhoto) {
      File(file.path).delete().ignore();
    }
    if (--job._batch.remaining == 0) job._batch.insertion.dispose();
  }

  Future<int> finish() {
    if (!active) return SynchronousFuture(0);
    if (_leaving case final pending?) return pending.future;
    final leave = _leaving = Completer<int>();
    _omitted = 0;
    _pump();
    return leave.future;
  }

  void _pump() {
    if (_disposed) return;
    if (_leaving != null) {
      for (final job in _jobs.toList()) {
        if (job.error != null || job.cloud && job._file == null) {
          _omitted++;
          _remove(job);
        }
      }
    }
    for (final job in _jobs.toList()) {
      if (!_jobs.contains(job)) continue;
      if (_running >= 2) break;
      if (job._operation == null && job.error == null && job._file == null) {
        _running++;
        unawaited(_export(job));
      }
    }
    // Only the head may decode or enter the document. A failure holds its place.
    final first = _jobs.firstOrNull;
    if (!_saving &&
        first != null &&
        first._file != null &&
        first.error == null) {
      _saving = true;
      unawaited(_commit(first, first._file!));
    }
    if (!active && !_saving) {
      _leaving?.complete(_omitted);
      _leaving = null;
    }
    notifyListeners();
  }

  Future<void> _export(PendingPhoto job) async {
    try {
      final operation = job._operation = job._batch.library.export(
        job.asset.id,
        onProgress: (value) {
          if (!_jobs.contains(job)) return;
          job.progress = value;
          if (_leaving != null && job.cloud) {
            scheduleMicrotask(_pump);
          } else if (job.visible) {
            notifyListeners();
          }
        },
      );
      final file = await operation.result;
      if (_jobs.contains(job)) {
        job._file = file;
      } else {
        File(file.path).delete().ignore();
      }
    } catch (e) {
      _fail(job, e);
    } finally {
      job._operation = null;
      _running--;
      _pump();
    }
  }

  void _fail(PendingPhoto job, Object error) {
    job.error = error is PhotoException ? error.code : PhotoError.unknown;
    job.visible = true;
    job._delay?.cancel();
  }

  Future<void> _commit(PendingPhoto job, PhotoFile file) async {
    String? name;
    try {
      name = await job._batch.save(job.asset, file);
      if (name == null) throw const PhotoException(.unknown);
      if (_jobs.contains(job)) {
        job._batch.insertion.insert(job.asset, name);
        _remove(job);
        name = null;
      }
    } catch (e) {
      _fail(job, e);
      if (job.asset is! MobileSystemPhoto) {
        job._file = null;
        File(file.path).delete().ignore();
      }
    } finally {
      _saving = false;
      _pump();
      if (name != null) {
        if (job.asset.isVideo) {
          MediaManager.deleteVideo(name).ignore();
        } else {
          AppFiles.deleteFile(AppFiles.getRealPath('image', name)).ignore();
        }
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final job in _jobs.toList()) {
      _remove(job);
    }
    _leaving?.complete(_omitted);
    super.dispose();
  }
}
