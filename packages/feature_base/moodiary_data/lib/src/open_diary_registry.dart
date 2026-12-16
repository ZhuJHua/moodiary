import 'dart:async';

import 'package:moodiary_models/moodiary_models.dart';

class OpenDiaryRegistry {
  final _mediaListeners = <Future<void> Function(Diary)>{};

  void Function() registerMediaReload(Future<void> Function(Diary) reload) {
    _mediaListeners.add(reload);
    return () => _mediaListeners.remove(reload);
  }

  /// Await the live editor swaps before dismissing a media mutation dialog.
  Future<void> reloadMedia(Diary diary) async {
    await Future.wait([
      for (final reload in _mediaListeners.toList()) reload(diary),
    ]);
  }

  // Key by editor, since several pages can have the same diary open.
  final _flushers = <Future<bool> Function()>{};

  int _generation = 0;

  void markEdited() => _generation++;

  void Function() registerFlush(Future<bool> Function() flush) {
    if (_flushers.add(flush)) markEdited();
    return () {
      if (_flushers.remove(flush)) markEdited();
    };
  }

  Future<bool> flushPendingEdits() async {
    while (true) {
      final start = _generation;
      final results = await Future.wait([
        for (final flush in _flushers.toList()) Future<bool>.sync(flush),
      ]);
      if (results.contains(false)) return false;
      if (_generation == start) return true;
    }
  }

  final Map<String, int> _open = <String, int>{};
  final StreamController<String> _closed = StreamController<String>.broadcast();

  Stream<String> get closed => _closed.stream;

  void open(String id) {
    if (id.isEmpty) return;
    _open[id] = (_open[id] ?? 0) + 1;
  }

  void close(String id) {
    final count = _open[id];
    if (count == null) return;
    if (count <= 1) {
      _open.remove(id);
      _closed.add(id);
    } else {
      _open[id] = count - 1;
    }
  }

  bool contains(String id) => _open.containsKey(id);

  Set<String> snapshot() => Set<String>.unmodifiable(_open.keys);

  /// 正处于编辑模式的日记；与“打开”不同，只读停留不算。
  final Set<String> _editing = <String>{};
  final StreamController<String> _editingEnded =
      StreamController<String>.broadcast();

  Stream<String> get editingEnded => _editingEnded.stream;

  void setEditing(String id, {required bool editing}) {
    if (id.isEmpty) return;
    if (editing) {
      _editing.add(id);
    } else if (_editing.remove(id)) {
      _editingEnded.add(id);
    }
  }

  Set<String> editingSnapshot() => Set<String>.unmodifiable(_editing);
  Future<void> dispose() async {
    _flushers.clear();
    _mediaListeners.clear();
    await Future.wait([_closed.close(), _editingEnded.close()]);
  }
}
