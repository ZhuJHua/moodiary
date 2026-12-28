import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:fast_image/fast_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart' as ft;
import 'package:moodiary_components/moodiary_components.dart' as components;
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart' as models;
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_router/moodiary_router.dart'
    show moodiaryRouteObserver;
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

import '../application/photo_imports.dart';
import '../application/recording_controller.dart';
import '../ime/ime_panel.dart';
import '../media.dart';
import '../toolbar/editor_command.dart';
import '../toolbar/editor_state.dart';
import '../toolbar/insert_item.dart';
import '../toolbar/link_sheet.dart';

part 'apple_tracking.dart';
part 'commands.dart';
part 'derived_state.dart';
part 'document_load.dart';
part 'header.dart';
part 'host.dart';
part 'media_controls.dart';
part 'meta_options.dart';
part 'nodes.dart';
part 'photo_insertion.dart';
part 'playback.dart';
part 'reference_overlays.dart';
part 'style.dart';
part 'transfer.dart';
part 'view.dart';

typedef EditorFont = ({String family, String path});

/// [excerpt] shows a hit that [label] does not, with the search markers kept.
typedef DiaryLinkCandidate = ({
  String id,
  String label,
  String? date,
  String? excerpt,
});

typedef DiaryLinkPreview = ({String text, String date, String? category});

void _log(String msg, {Object? error, StackTrace? stack, int level = 0}) {
  developer.log(
    msg,
    name: 'MoodiaryEditor',
    error: error,
    stackTrace: stack,
    level: level,
  );
}

class MoodiaryEditor extends ConsumerStatefulWidget {
  final MoodiaryEditorController? controller;

  final String initialContent;
  final String? initialContentText;
  final ValueChanged<TiptapMetadata>? onMetadataChanged;

  final bool readOnly;

  final ValueChanged<String>? onChanged;
  final void Function(String content, String plainText)? onChangedWithText;

  final ValueChanged<int>? onActiveHeadingChanged;

  final void Function(List<String> images, int index, List<Object> heroTags)?
  onImageTap;

  final ValueChanged<String>? onUrlTap;

  final void Function(String src, String name, String? mime)? onAttachmentTap;

  final Future<Duration?> Function(String name, Duration position)?
  onVideoFullscreen;

  final Future<String?> Function(String dataUri, String name)? onSaveImage;

  final Future<List<DiaryLinkCandidate>> Function(String query)?
  onRequestLinkCandidates;

  /// Completes with null when the diary no longer exists.
  final Future<DiaryLinkPreview?> Function(String id)? onRequestLinkPreview;

  final ValueChanged<String>? onOpenDiaryLink;

  final String? metaJson;

  final bool metaReady;

  final String? linksJson;

  final ValueChanged<BuildContext>? onPickDate;
  final ValueChanged<BuildContext>? onPickTime;
  final VoidCallback? onPickCategory;
  final VoidCallback? onAddTag;
  final ValueChanged<int>? onRemoveTag;

  final ValueChanged<String>? onChangeMood;

  final ValueChanged<String>? onChangeWeather;

  final VoidCallback? onClearWeather;

  final VoidCallback? onFetchWeather;

  final VoidCallback? onFetchPosition;

  final VoidCallback? onLocateForPlaces;

  final ValueChanged<String>? onPickPlace;

  final VoidCallback? onNewPlace;

  final VoidCallback? onManagePlaces;

  final VoidCallback? onClearPosition;

  final VoidCallback? onOpenGraph;

  final bool firstLineIndent;

  final double fontScale;

  final EditorFont? Function()? fontResolver;

  final MediaResolver? mediaResolver;

  final bool compactHeader;

  const MoodiaryEditor({
    super.key,
    this.controller,
    this.initialContent = '',
    this.initialContentText,
    this.onMetadataChanged,
    this.readOnly = false,
    this.onChanged,
    this.onChangedWithText,
    this.onActiveHeadingChanged,
    this.onImageTap,
    this.onUrlTap,
    this.onAttachmentTap,
    this.onVideoFullscreen,
    this.onSaveImage,
    this.onRequestLinkCandidates,
    this.onRequestLinkPreview,
    this.onOpenDiaryLink,
    this.metaJson,
    this.metaReady = true,
    this.linksJson,
    this.onPickDate,
    this.onPickTime,
    this.onPickCategory,
    this.onAddTag,
    this.onRemoveTag,
    this.onChangeMood,
    this.onChangeWeather,
    this.onClearWeather,
    this.onFetchWeather,
    this.onFetchPosition,
    this.onLocateForPlaces,
    this.onPickPlace,
    this.onNewPlace,
    this.onManagePlaces,
    this.onClearPosition,
    this.onOpenGraph,
    this.firstLineIndent = false,
    this.fontScale = 1.0,
    this.fontResolver,
    this.mediaResolver,
    this.compactHeader = false,
  });

  @override
  ConsumerState<MoodiaryEditor> createState() => _MoodiaryEditorState();
}

bool _isSafeMediaName(String name) {
  if (name.contains('/') || name.contains('\\') || name.contains('..')) {
    return false;
  }
  if (name.startsWith('image-')) return name.length > 'image-'.length;
  if (name.startsWith('audio-')) return name.length > 'audio-'.length;
  if (name.startsWith('video-')) return name.length >= 42;
  if (name.startsWith('file-')) return name.length > 'file-'.length;
  return false;
}

enum EditorFocusTarget { none, editor }

typedef EditorSearchState = ({String query, int total, int current});

class MoodiaryEditorController {
  MoodiaryEditorController({RecordingController? recording})
    : recording = recording ?? RecordingController();

  final photos = PhotoImports();
  bool get hasPendingMedia => photos.active || recording.active;

  PhotoInsertion? photoInsertion() {
    final host = _host;
    final valid = insertionGuard(checkRevision: false);
    return host != null && valid() ? _PhotoInsertion(host, valid) : null;
  }

  Future<void> finishPhotos() async {
    final count = await photos.finish();
    if (count > 0) toast.info(message: l10n.picker.notAdded(count: count));
  }

  final RecordingController recording;

  void dispose() {
    photos.dispose();
    recording.dispose();
  }

  Future<bool> finishRecording() async {
    final valid = insertionGuard(checkRevision: false);
    try {
      await recording.finish((file) async {
        if (!valid()) throw StateError('The diary is no longer editable');
        await exec(.insertAudio, {
          'name': file.fileName,
          'displayName': l10n.editor.recording.name(
            time: TimeFormat.clock(file.startedAt),
          ),
          'focus': false,
        });
      });
    } catch (_) {
      toast.error(message: l10n.editor.recording.failed);
      if (recording.active) panel.showPanel(.record);
    }
    return !recording.active;
  }

  Future<void> pauseRecording(RecordingPause reason) async {
    if (!recording.active) return;
    try {
      await recording.pause(reason);
    } catch (_) {
      toast.error(message: l10n.editor.recording.failed);
    }
  }

  MoodiaryEditorHost? _host;

  final _state = ValueNotifier<EditorState>(.empty);
  final _focus = ValueNotifier<EditorFocusTarget>(.none);
  final _search = ValueNotifier<EditorSearchState?>(null);
  final _searchOpen = ValueNotifier<bool>(false);
  final _selectedCount = ValueNotifier<int>(0);

  late final ImeTarget imeTarget = _EditorImeTarget(this);

  final panel = ImePanelController<EditorPanel>();

  int _suspensions = 0;
  EditorFocusTarget _resumeTo = .none;
  Future<void> _suspended = Future.value();

  bool get panelOpen => panel.type == .custom && panel.panel != .block;

  // Synchronous document changes precede debounced content and metadata.
  VoidCallback? onDocumentEdited;

  bool Function() insertionGuard({bool checkRevision = true}) {
    final host = _host;
    if (host == null) return () => false;
    final generation = host._generation, revision = host.editor.revision;
    return () =>
        identical(_host, host) &&
        !host._disposed &&
        !host.readOnly &&
        !host._loading &&
        generation == host._generation &&
        (!checkRevision || revision == host.editor.revision);
  }

  /// File-picker insertion pipeline for native file drops.
  Future<bool> Function(InsertItem kind, String path)? insertFile;

  /// Snaps to the nearest block edge; returns y in window coordinates.
  double? dropBoundary(Offset global, {bool select = false}) {
    final host = _host;
    if (host == null || host.readOnly || host._loading) return null;
    final view = host.editorKey.currentState;
    final geometry = view?.geometry;
    if (geometry == null || geometry is! RenderBox) return null;
    final box = geometry as RenderBox;
    if (!box.attached) return null;
    final local = box.globalToLocal(global);
    final position = geometry.positionForOffset(local);
    final rect = geometry.rowRect(position);
    final after = local.dy >= rect.center.dy;
    if (select) {
      view?.finishComposition();
      final doc = host.editor.state.doc;
      final resolved = doc.resolve(position.clamp(0, doc.content.size));
      final boundary = resolved.depth > 0
          ? (after ? resolved.after(1) : resolved.before(1))
          : position + (after ? resolved.nodeAfter?.nodeSize ?? 0 : 0);
      host.clearHeldSelection();
      host.editor.setSelection(ft.GapSelection(boundary));
      host.bodyFocus.requestFocus();
    }
    return box.localToGlobal(after ? rect.bottomLeft : rect.topLeft).dy;
  }

  bool Function()? dismissTransient;
  ValueChanged<InsertItem>? insertItem;

  Future<void> editLink(BuildContext context) async {
    final host = _host;
    if (host == null || host.readOnly) return;
    final state = host.state.value, generation = host._generation;
    if (state.inCodeBlock || state.has(.code)) return;
    final input = await withInputSuspended(
      () => showLinkSheet(
        context,
        text: state.link?.text ?? state.selectedText,
        href: state.link?.href ?? '',
      ),
    );
    if (!context.mounted ||
        !identical(_host, host) ||
        generation != host._generation ||
        input == null) {
      return;
    }
    await exec(.setLink, {'text': input.text, 'href': input.href});
  }

  void _bind(MoodiaryEditorHost host) {
    final old = _host;
    if (old != null) _unbind(old);
    _host = host;
    host.state.addListener(_syncState);
    host.focusTarget.addListener(_syncFocus);
    host.search.addListener(_syncSearch);
    host._selectedCount.addListener(_syncSelectedCount);
    // Can run after a listening toolbar has built in the same frame.
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (identical(_host, host)) _syncAll();
      });
    } else {
      _syncAll();
    }
  }

  void _syncAll() {
    _syncState();
    _syncFocus();
    _syncSearch();
    _syncSelectedCount();
  }

  void _syncState() => _state.value = _host?.state.value ?? EditorState.empty;
  void _syncFocus() =>
      _focus.value = _host?.focusTarget.value ?? EditorFocusTarget.none;
  void _syncSearch() => _search.value = _host?.search.value;
  void _syncSelectedCount() =>
      _selectedCount.value = _host?._selectedCount.value ?? 0;

  void _unbind(MoodiaryEditorHost host) {
    if (!identical(_host, host)) return;
    host.state.removeListener(_syncState);
    host.focusTarget.removeListener(_syncFocus);
    host.search.removeListener(_syncSearch);
    host._selectedCount.removeListener(_syncSelectedCount);
    _host = null;
  }

  ValueListenable<EditorState> get state => _state;

  ValueListenable<EditorFocusTarget> get focusTarget => _focus;

  ValueListenable<EditorSearchState?> get search => _search;

  ValueListenable<bool> get searchOpen => _searchOpen;

  /// Characters in the desktop text selection; 0 without one.
  ValueListenable<int> get selectedCharacterCount => _selectedCount;

  Future<void> exec(EditorCommand command, [Map<String, Object?>? args]) async {
    await _host?.exec(command, args);
  }

  Future<void> pauseMedia() => _host?.pauseMedia() ?? Future.value();

  Future<void> flush() async {
    await _host?.flush();
  }

  EditorFocusTarget _searchSource = .none;
  _SelectionSnapshot? _searchSnapshot;
  final _replaceOpen = ValueNotifier(false);
  ValueListenable<bool> get replaceOpen => _replaceOpen;

  void toggleReplace() => _replaceOpen.value = !_replaceOpen.value;

  void openReplace() {
    _replaceOpen.value = true;
    openSearch();
  }

  void openSearch() {
    _focusPending = false;
    if (_searchOpen.value) return;
    _searchSource = _focus.value;
    _searchSnapshot = _host?._captureSelection();
    _searchOpen.value = true;
  }

  Future<void> closeSearch() async {
    _searchOpen.value = false;
    _replaceOpen.value = false;
    _search.value = null;
    await exec(.clearSearch);
    final source = _searchSource, snapshot = _searchSnapshot;
    _searchSource = .none;
    _searchSnapshot = null;
    _host?._restoreSelection(snapshot, reveal: source == .editor);
    if (_focus.value == .none && source == .editor) await focus();
  }

  Future<void> focus() async {
    await _host?.focus();
  }

  Future<void> blur() async {
    _focusPending = false;
    await _host?.blur();
  }

  bool _focusPending = false;

  void focusWhenReady() {
    if (_searchOpen.value || _suspensions > 0) return;
    _focusPending = true;
    _applyPendingFocus();
  }

  void _applyPendingFocus() {
    final host = _host;
    if (!_focusPending ||
        host == null ||
        host.readOnly ||
        _searchOpen.value ||
        _suspensions > 0) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_focusPending ||
          !identical(_host, host) ||
          host.readOnly ||
          _searchOpen.value ||
          _suspensions > 0) {
        return;
      }
      _focusPending = false;
      unawaited(host.focus());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void clearHeldSelection() => _host?.clearHeldSelection();

  Future<void> holdSelection() =>
      _host?.holdSelection() ?? SynchronousFuture<void>(null);

  InputSuspension suspendInput() {
    _focusPending = false;
    if (_suspensions++ == 0) {
      _resumeTo = _focus.value;
      _suspended = _suspend(_resumeTo);
    }
    return InputSuspension._(this, _suspended);
  }

  Future<T> withInputSuspended<T>(Future<T> Function() open) async {
    final suspension = suspendInput();
    try {
      await suspension.ready;
      return await open();
    } finally {
      await suspension.resume();
    }
  }

  Future<void> _suspend(EditorFocusTarget focus) async {
    final active = focus != .none || panel.type != .none;
    if (active) await holdSelection();
    FocusManager.instance.primaryFocus?.unfocus();
    if (active) await panel.release();
  }

  Future<void> _endSuspension() async {
    if (--_suspensions > 0) return;
    final target = _resumeTo;
    _resumeTo = .none;
    await _suspended;
    if (target == .none) {
      if (_suspensions == 0) clearHeldSelection();
      return;
    }
    // A field in a closing overlay hides the keyboard one frame later; wait, or
    // it takes ours down with it.
    await _textFieldReleased();
    await panel.keyboardGone();
    // Back from a permission dialog or the camera, the window has no focus yet.
    await _appResumed();
    if (_suspensions > 0) return;
    if (_focus.value != .none) {
      clearHeldSelection();
      return;
    }
    await focus();
  }

  final _audioDurations = ValueNotifier<Map<String, Duration>>(const {});
  ValueListenable<Map<String, Duration>> get audioDurations => _audioDurations;

  void scrollToAudio(String name) {
    final host = _host;
    final geometry = host?.editorKey.currentState?.geometry;
    if (host == null || geometry == null) return;
    int? target;
    host.editor.state.doc.descendants((node, position, parent, index) {
      if (node.type == 'audio' && node.attrs['src'] == name) {
        target ??= position;
      }
      return target == null;
    });
    if (target case final position?) {
      host.setScrollY(geometry.rowRect(position).top + geometry.scrollOffset);
    }
  }

  Future<void> scrollToHeading(int index) async {
    await _host?.scrollToHeading(index);
  }

  bool get bodyEndVisible =>
      _host?._loading == false &&
      _host?.editorKey.currentState?.contentEndVisible == true;

  double getScrollY() => _host?.getScrollY() ?? 0;

  void setScrollY(double value) => _host?.setScrollY(value);
  Future<void> resumeVideo(String name, Duration position) async =>
      _host?.resumeVideo(name, position);
  Future<void> swapDocument({
    required String content,
    String? contentText,
    double scrollY = 0,
    bool keepCaret = false,
  }) async {
    await _host?.swapDocument(
      content: content,
      contentText: contentText,
      scrollY: scrollY,
      keepCaret: keepCaret,
    );
  }
}

Future<void> _textFieldReleased() async {
  final manager = FocusManager.instance;
  bool editing() =>
      manager.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>() !=
      null;
  if (!editing()) return;
  final released = Completer<void>();
  void onFocus() {
    if (!editing() && !released.isCompleted) released.complete();
  }

  manager.addListener(onFocus);
  await released.future;
  manager.removeListener(onFocus);
}

Future<void> _appResumed() async {
  if (WidgetsBinding.instance.lifecycleState == .resumed) return;
  final resumed = Completer<void>();
  final listener = AppLifecycleListener(onResume: resumed.complete);
  await resumed.future;
  listener.dispose();
}

final class InputSuspension {
  final MoodiaryEditorController _controller;
  final Future<void> ready;
  bool _resumed = false;

  InputSuspension._(this._controller, this.ready);

  Future<void> resume() async {
    if (_resumed) return;
    _resumed = true;
    await _controller._endSuspension();
  }
}

final class _EditorImeTarget implements ImeTarget {
  final MoodiaryEditorController _controller;

  _EditorImeTarget(this._controller);

  @override
  late final ValueListenable<bool> focused = _FocusedListenable(
    _controller._focus,
  );

  @override
  Future<bool> suppressKeyboard(bool suppressed) async =>
      await _controller._host?.suppressKeyboard(suppressed) ?? false;

  @override
  Future<void> dismiss() async => _controller._host?.dismissKeyboard();
}

class _FocusedListenable extends ValueNotifier<bool> {
  _FocusedListenable(ValueListenable<EditorFocusTarget> source)
    : super(source.value != EditorFocusTarget.none) {
    source.addListener(() => value = source.value != EditorFocusTarget.none);
  }
}
