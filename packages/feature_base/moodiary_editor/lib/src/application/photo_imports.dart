import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:moodiary_files/moodiary_files.dart';

abstract interface class PhotoInsertion {
  void insert(PhotoAsset asset, String name);
  void dispose();
}

typedef PhotoSave = Future<String?> Function(PhotoAsset asset, PhotoFile file);

class PendingPhoto {
  PendingPhoto._(this.asset, this._library, this._target, this._save);
  final PhotoAsset asset;
  final PhotoLibrary _library;
  final PhotoInsertion _target;
  final PhotoSave _save;
  PhotoError? error;

  /// Set only while the original downloads from iCloud.
  double? progress;
}

/// Imports one photo at a time, in order. A failed one holds its place until it
/// is retried or removed.
class PhotoImports extends ChangeNotifier {
  final _jobs = <PendingPhoto>[];
  bool get active => _jobs.isNotEmpty;

  // Local photos are usually done before the strip would show.
  Timer? _delay;
  bool _shown = false;
  List<PendingPhoto> get visible => _shown ? _jobs : const [];

  PhotoOperation<PhotoFile>? _export;
  Future<void>? _work;
  bool _leaving = false, _disposed = false;
  int _omitted = 0;

  void add(
    PhotoLibrary library,
    List<PhotoAsset> assets,
    PhotoInsertion target,
    PhotoSave save,
  ) {
    _jobs.addAll([
      for (final a in assets) PendingPhoto._(a, library, target, save),
    ]);
    _delay ??= Timer(const Duration(milliseconds: 300), () {
      _shown = true;
      _notify();
    });
    _start();
  }

  void retry(PendingPhoto job) {
    job.error = null;
    _start();
  }

  void remove(PendingPhoto job) {
    if (job == _jobs.first) _export?.cancel().ignore();
    _drop(job);
    _start();
  }

  /// Finishes the local photos. Returns how many failed or remote ones it left.
  Future<int> finish() async {
    _omitted = 0;
    _leaving = true;
    final first = _jobs.firstOrNull;
    if (first?.progress != null) _export?.cancel().ignore();
    if (first?.error != null) {
      _omitted++;
      _drop(first!);
    }
    await _start();
    _leaving = false;
    return _omitted;
  }

  Future<void> _start() {
    _notify();
    return _work ??= _run().whenComplete(() => _work = null);
  }

  Future<void> _run() async {
    while (_jobs.isNotEmpty && _jobs.first.error == null) {
      await _import(_jobs.first);
      _notify();
    }
  }

  Future<void> _import(PendingPhoto job) async {
    try {
      final export = _export = job._library.export(
        job.asset.id,
        onProgress: (value) {
          job.progress = value;
          if (_leaving) _export?.cancel().ignore();
          _notify();
        },
      );
      final file = await export.result;
      _export = null;
      job.progress = null;
      try {
        final name = await job._save(job.asset, file);
        if (name == null) throw const PhotoException(.unknown);
        if (_jobs.contains(job)) job._target.insert(job.asset, name);
      } finally {
        File(file.path).delete().ignore();
      }
      _drop(job);
    } catch (e) {
      _export = null;
      job.progress = null;
      if (!_jobs.contains(job)) return;
      if (_leaving) {
        _omitted++;
        _drop(job);
      } else {
        job.error = e is PhotoException ? e.code : .unknown;
        _shown = true;
      }
    }
  }

  void _drop(PendingPhoto job) {
    if (!_jobs.remove(job)) return;
    if (!_jobs.any((j) => j._target == job._target)) job._target.dispose();
    if (_jobs.isEmpty) {
      _delay?.cancel();
      _delay = null;
      _shown = false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _delay?.cancel();
    _export?.cancel().ignore();
    _jobs.clear();
    super.dispose();
  }
}
