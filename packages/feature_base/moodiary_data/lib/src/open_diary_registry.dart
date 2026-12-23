import 'dart:async';

import 'package:moodiary_models/moodiary_models.dart';

enum RemoteWriteResult { applied, deferredEditing, deferredOpen }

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

  /// Diaries in edit mode. Unlike open ones, a read-only view does not count.
  final _editing = <String, Set<Object>>{};
  final _writes = <String, Completer<void>>{};
  bool deferredPull = false;
  Future<void>? beginEditing(String id, Object token) {
    setEditing(id, editing: true, token: token);
    return _writes[id]?.future;
  }

  Future<RemoteWriteResult> runRemoteWrite(
    String id,
    Future<void> Function() body, {
    bool deferIfOpen = false,
  }) async {
    while (_writes.containsKey(id)) {
      await _writes[id]!.future;
    }
    if (_editing.containsKey(id)) return .deferredEditing;
    if (deferIfOpen && contains(id)) return .deferredOpen;
    final done = _writes[id] = Completer<void>();
    try {
      await body();
      return .applied;
    } finally {
      _writes.remove(id);
      done.complete();
    }
  }

  final StreamController<String> _editingEnded =
      StreamController<String>.broadcast();

  Stream<String> get editingEnded => _editingEnded.stream;

  void setEditing(String id, {required bool editing, Object? token}) {
    if (id.isEmpty) return;
    if (editing) {
      (_editing[id] ??= {}).add(token ?? this);
    } else if (_editing[id]?.remove(token ?? this) == true &&
        _editing[id]!.isEmpty) {
      _editing.remove(id);
      _editingEnded.add(id);
    }
  }

  Set<String> editingSnapshot() => Set<String>.unmodifiable(_editing.keys);
  Future<void> dispose() async {
    _flushers.clear();
    _mediaListeners.clear();
    await Future.wait([_closed.close(), _editingEnded.close()]);
  }
}
