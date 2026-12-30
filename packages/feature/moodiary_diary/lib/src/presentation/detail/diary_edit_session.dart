import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_models/moodiary_models.dart';

enum DiarySaveStatus { idle, saving, saved, failed }

enum DiaryExitResult { unchanged, saved, failed, cancelled }

class DiaryEditSession extends ChangeNotifier with WidgetsBindingObserver {
  DiaryEditSession(
    this.container, {
    required String? diaryId,
    String? initialCategoryId,
    required this.editor,
    required this.shouldCount,
    this.onDocumentChanged,
  }) : provider = editControllerProvider(
         diaryId,
         defaultType: .tiptap,
         defaultCategoryId: initialCategoryId,
       ),
       isDraft = diaryId == null,
       _registry = container.read(openDiaryRegistryProvider) {
    WidgetsBinding.instance.addObserver(this);
    editor.onDocumentEdited = () {
      _pendingInput = true;
      _registry.markEdited();
      _hold();
    };
    editor.photos.addListener(_mediaChanged);
    editor.recording.addListener(_mediaChanged);
    _unregisterMedia = _registry.registerMediaReload(_reloadMedia);
    _unregisterFlush = _registry.registerFlush(flush);
    if (diaryId != null) _open(diaryId);
    _guard = container.listen(provider, (_, next) {
      if (_id == null && next.value != null) _open(next.requireValue.id);
    }, fireImmediately: true);
    controller = container.read(provider.notifier);
    _events = container
        .read(diaryRepositoryProvider)
        .diaryEvents
        .listen(_follow);
    _timer = Timer.periodic(const Duration(seconds: 1), _tick);
  }

  final ProviderContainer container;
  final EditControllerProvider provider;
  final bool isDraft;
  final MoodiaryEditorController editor;
  final bool Function() shouldCount;
  final ValueChanged<Diary>? onDocumentChanged;
  final OpenDiaryRegistry _registry;
  late final VoidCallback _unregisterFlush, _unregisterMedia;
  late final StreamSubscription<DiaryEvent> _events;
  late final ProviderSubscription<AsyncValue<Diary>> _guard;
  late final EditController controller;
  Diary? get diary => active ? _guard.read().value : null;
  String? _id;
  String? get id => _id;
  bool _active = true;
  bool get active => _active && !_disposed;
  bool _disposed = false;
  bool _editing = false;
  bool get editing => _editing;
  String? _reserved;
  bool _entering = false;
  bool get entering => _entering;
  int _generation = 0;
  bool _pendingInput = false;
  bool _dirty = false;
  bool get dirty => _dirty;
  int _revision = 0;
  Timer? _debounce;
  Timer? _idle;
  late final Timer _timer;
  final elapsed = ValueNotifier(0);
  String? _shownId, _shownContent;
  ({String content, String contentText})? _exitEdit;
  DiarySaveStatus _status = .idle;
  DiarySaveStatus get saveStatus => _status;
  DateTime? _savedAt;
  DateTime? get sessionSavedAt => _savedAt;
  DateTime? get lastSavedAt =>
      _savedAt ?? (controller.isPersisted ? diary?.lastModified : null);

  void _open(String id) {
    _id = id;
    _registry.open(id);
  }

  void _follow(DiaryEvent event) {
    if (!active || editing && (_reserved != null || _pendingInput)) return;
    if (event case DiaryCreated(:final diary) || DiaryUpdated(:final diary)) {
      if (diary.id == (_shownId ?? id) && diary.content != _shownContent) {
        unawaited(showDocument(diary, scrollY: editor.getScrollY()));
      }
    }
  }

  void _tick(Timer _) {
    if (!active || !editing) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if ((lifecycle == null || lifecycle == .resumed) && shouldCount()) {
      elapsed.value++;
    }
  }

  void invalidatePendingEdits() => _generation++;

  bool Function() editingCheck() {
    final generation = _generation;
    return () => active && editing && generation == _generation;
  }

  void noteContent(String content) => _shownContent ??= content;

  Future<void> showDocument(Diary target, {double scrollY = 0}) {
    final keepCaret = target.id == (_shownId ?? id);
    _shownId = target.id;
    _shownContent = target.content;
    onDocumentChanged?.call(target);
    return editor.swapDocument(
      content: target.content,
      contentText: target.contentText,
      scrollY: scrollY,
      keepCaret: keepCaret,
    );
  }

  Future<void> _reloadMedia(Diary diary) async {
    if (!active ||
        !editing ||
        diary.id != (_shownId ?? id) ||
        diary.content == _shownContent) {
      return;
    }
    if (dirty || _pendingInput || _mediaPending) {
      throw StateError('Diary changed during media update');
    }
    await showDocument(diary, scrollY: editor.getScrollY());
  }

  Future<bool> enterEdit() async {
    if (!active || entering || editing) return false;
    _entering = true;
    final generation = _generation;
    bool currentSession() => active && generation == _generation;

    try {
      final Diary current;
      try {
        current = diary ?? await container.read(provider.future);
      } catch (_) {
        return false;
      }
      if (!currentSession()) return false;
      _reserved = current.id;
      final waiting = _registry.beginEditing(current.id, this);
      if (waiting != null) await waiting;
      if (!currentSession()) return false;
      final fresh = controller.isPersisted
          ? await controller.reloadForEditing()
          : current;
      if (!currentSession() || fresh == null) return false;
      if (_shownContent != fresh.content && _shownContent != null) {
        await showDocument(fresh, scrollY: editor.getScrollY());
        if (!currentSession()) return false;
      }
      _shownContent = fresh.content;
      _generation++;
      _editing = true;
      _releaseIfIdle();
      notifyListeners();
      return true;
    } finally {
      _entering = false;
      if (!editing) _releaseEditing();
    }
  }

  void _releaseEditing() {
    if (_reserved case final id?) {
      _registry.setEditing(id, editing: false, token: this);
      _reserved = null;
    }
  }

  bool _mediaPending = false;
  void _mediaChanged() {
    final pending = editor.hasPendingMedia;
    if (pending == _mediaPending) return;
    _mediaPending = pending;
    if (pending) {
      _registry.markEdited();
      _hold();
    } else {
      _releaseIfIdle();
    }
  }

  // Sync skips a held diary, so hold it only around input, pending media and
  // unsaved edits.
  void _hold() {
    if (!active || !editing) return;
    if (_reserved == null) {
      if (id case final id?) {
        _reserved = id;
        _registry.setEditing(id, editing: true, token: this);
      }
    }
    _idle?.cancel();
    _idle = Timer(const Duration(seconds: 10), _releaseIfIdle);
  }

  void _releaseIfIdle() {
    if (editing && !dirty && !_pendingInput && !_mediaPending) {
      _releaseEditing();
    }
  }

  void leaveEdit() {
    if (!editing || !active) return;
    _editing = false;
    _releaseEditing();
    notifyListeners();
  }

  void changeContent(String content, String plain) {
    if (_disposed) return;
    _pendingInput = false;
    _shownContent = content;
    markDirty();
    if (!active) {
      _exitEdit = (content: content, contentText: plain);
      return;
    }
    controller.changeContent(content, contentText: plain);
  }

  void markDirty() {
    if (_disposed) return;
    _registry.markEdited();
    _dirty = true;
    _revision++;
    if (!active || !editing) return;
    _hold();
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), _save);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == .paused || state == .inactive || state == .hidden) {
      unawaited(flush());
    }
  }

  Future<bool> _finishMedia() async {
    _debounce?.cancel();
    if (editor.photos.active) await editor.finishPhotos();
    return editor.finishRecording();
  }

  Future<bool> flush({bool leaving = false}) async {
    if (!active) return true;
    if (leaving && !await _finishMedia()) return false;
    if (!active) return true;
    await editor.flush();
    if (dirty) await _save();
    _releaseIfIdle();
    return !active || !dirty;
  }

  Future<void> _save() async {
    if (!active || !dirty) return;
    if (_status != .saving) {
      _status = .saving;
      notifyListeners();
    }
    while (active) {
      _debounce?.cancel();
      final revision = _revision;
      final result = await controller.autoSave();
      if (!active) return;
      final ok = result == .saved;
      if (ok && revision != _revision) continue;
      if (!dirty && _status == .saved) return;
      if (ok) _dirty = false;
      _status = ok ? .saved : .failed;
      if (ok && controller.isPersisted) _savedAt = DateTime.now();
      if (_idle?.isActive == false) _releaseIfIdle();
      notifyListeners();
      return;
    }
  }

  Future<DiaryExitResult> saveAndExit() async {
    final current = editingCheck();
    if (!current()) return .cancelled;
    if (!await _finishMedia()) return .cancelled;
    if (!current()) return .cancelled;
    await editor.flush();
    if (!current()) return .cancelled;
    final changed = dirty;
    while (dirty) {
      await _save();
      if (!current()) return .cancelled;
      if (_status == .failed) return .failed;
    }
    leaveEdit();
    return changed && controller.isPersisted ? .saved : .unchanged;
  }

  void deactivate() => _active = false;

  void activate() {
    _active = true;
    final pending = _exitEdit;
    if (pending != null) {
      _exitEdit = null;
      scheduleMicrotask(() {
        if (!_disposed && _shownContent == pending.content) {
          changeContent(pending.content, pending.contentText);
        }
      });
    }
  }

  Future<void> _finish() async {
    try {
      if (dirty) await controller.autoSave(finalEdit: _exitEdit);
    } finally {
      if (_id case final id?) {
        _registry.close(id);
        _releaseEditing();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    editor.onDocumentEdited = null;
    editor.photos.removeListener(_mediaChanged);
    editor.recording.removeListener(_mediaChanged);
    _unregisterMedia();
    _unregisterFlush();
    _guard.close();
    _events.cancel();
    _timer.cancel();
    elapsed.dispose();
    _debounce?.cancel();
    _idle?.cancel();
    unawaited(_finish());
    super.dispose();
  }
}
