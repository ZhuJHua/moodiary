import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/application/diary_meta_references.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import '../place/place_editor.dart';
import 'hop_history.dart';

enum _Mode { read, edit }

typedef DiaryPaneData = ({
  Diary? diary,
  MoodiaryEditorController controller,
  bool editing,
  String saveStatus,
  DateTime? lastSavedAt,
  ValueListenable<int?> characterCount,
  ValueListenable<int> elapsed,
  int incoming,
  int outgoing,
  VoidCallback onNewPlace,
  ValueChanged<BuildContext>? onPickDate,
  ValueChanged<BuildContext>? onPickTime,
  VoidCallback? onPickCategory,
  VoidCallback? onAddTag,
  ValueChanged<DiaryMood?> onChangeMood,
  ValueChanged<String> onChangeWeather,
  VoidCallback onClearWeather,
  ValueChanged<String> onPickPlace,
  VoidCallback onClearPosition,
});

class DiaryPage extends ConsumerStatefulWidget {
  final String? diaryId;

  final String? initialCategoryId;

  final bool startInEdit;

  /// A pane host owns navigation and can place live metadata beside the editor.
  final ValueChanged<String>? onOpenDiary;
  final Widget Function(Diary?, MoodiaryEditorController, bool, Widget)?
  paneBuilder;
  final Widget Function(DiaryPaneData data, Widget body)? desktopPaneBuilder;
  final String Function(DateTime time)? editorDateFormat;

  const DiaryPage({
    super.key,
    this.diaryId,
    this.initialCategoryId,
    this.startInEdit = false,
    this.onOpenDiary,
    this.paneBuilder,
    this.desktopPaneBuilder,
    this.editorDateFormat,
  });

  factory DiaryPage.fromRoute(GoRouterState state) => DiaryPage(
    diaryId: state.params['diary_id'] as String?,
    initialCategoryId: state.params['category_id'] as String?,
    startInEdit: state.params['edit'] as bool? ?? false,
  );

  @override
  ConsumerState<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends ConsumerState<DiaryPage>
    with WidgetsBindingObserver, RouteAware {
  static const _autoSaveDebounce = Duration(seconds: 2);

  InputSuspension? _routeSuspension;

  _Mode _mode = .read;

  bool _active = true;

  bool _dirty = false;

  ({String content, String contentText})? _exitEdit;

  int _editRevision = 0;

  bool _autoFillTried = false;

  bool _weatherTouched = false;
  bool _placeTouched = false;

  LatLng? _fix;

  Timer? _autoSaveTimer;

  String _saveStatus = 'idle';

  DateTime? _lastSavedAt;

  final ValueNotifier<int> _elapsed = ValueNotifier<int>(0);
  Timer? _writingTimer;

  late EditController _notifier;

  String? _guardId;

  String? _editingId;

  ProviderSubscription<AsyncValue<Diary>>? _guardSub;

  final HopHistory _hops = HopHistory();

  bool _hopping = false;

  bool _selfReplace = false;

  int _routeRevision = 0;

  Diary? _hopTarget;

  String? _shownContent;

  List<Diary> _outLinks = const [];
  List<Diary> _inLinks = const [];
  StreamSubscription<DiaryEvent>? _linksSub;
  Timer? _linksDebounce;

  int _linksToken = 0;

  String? _linksFor;

  final _scaffoldKey = GlobalKey<MScaffoldState>();

  late final _registry = ref.read(openDiaryRegistryProvider);
  late final VoidCallback _unregisterFlush;
  late final VoidCallback _unregisterMedia;
  final _editorController = MoodiaryEditorController();

  final ValueNotifier<int> _activeHeading = ValueNotifier<int>(-1);

  final _headings = ValueNotifier<List<({int level, String text})>>(const []);
  final _characterCount = ValueNotifier<int?>(null);
  bool _statusBarMounted = false;

  late EditControllerProvider _provider = _routeProvider;

  EditControllerProvider get _routeProvider => editControllerProvider(
    widget.diaryId,
    defaultType: .tiptap,
    defaultCategoryId: widget.initialCategoryId,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _editorController.onDocumentEdited = _registry.markEdited;
    _unregisterMedia = _registry.registerMediaReload(_reloadMedia);
    _unregisterFlush = _registry.registerFlush(() async {
      await _flushOnBackground();
      return !_active || !_dirty;
    });
    _writingTimer = .periodic(
      const Duration(seconds: 1),
      (_) => _elapsed.value++,
    );
    _notifier = ref.read(_provider.notifier);
    _mode = .read;
    final id = widget.diaryId;
    if (id != null) {
      _guardId = id;
      _registry.open(id);
      _hops.reset(id);
      _syncEditing();
    } else {
      _guardSub = ref.listenManual(_provider, (_, next) {
        final diary = next.value;
        if (diary != null && _guardId == null) {
          _guardId = diary.id;
          _registry.open(diary.id);
          _syncEditing();
        }
      }, fireImmediately: true);
    }
    if (widget.startInEdit) {
      unawaited(_enterEdit(focus: widget.diaryId == null));
    }
    _linksSub = ref.read(diaryRepositoryProvider).diaryEvents.listen((event) {
      if (_mode != .edit) {
        _linksDebounce?.cancel();
        _linksDebounce = Timer(const Duration(milliseconds: 400), _loadLinks);
      }
      if (event case DiaryCreated(:final diary) || DiaryUpdated(:final diary)) {
        _followExternalEdit(diary);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) moodiaryRouteObserver.subscribe(this, route);
  }

  @override
  void didPushNext() {
    _routeSuspension ??= _editorController.suspendInput();
  }

  @override
  void didPopNext() {
    unawaited(_routeSuspension?.resume());
    _routeSuspension = null;
  }

  @override
  void didPop() {
    unawaited(_editorController.blur());
    unawaited(_editorController.flush());
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void didUpdateWidget(covariant DiaryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diaryId == widget.diaryId) return;
    final revision = ++_routeRevision;
    final self = _selfReplace;
    _selfReplace = false;
    final newId = widget.diaryId;
    if (newId == null) return;
    if (self) {
      _onDiaryChanged(newId);
    } else {
      // flush 可能更新 Riverpod 状态，放到 build 外执行
      unawaited(Future.microtask(() => _applyExternalSwap(newId, revision)));
    }
  }

  void _onDiaryChanged(String newId) {
    final oldId = _guardId;
    _guardSub?.close();
    _guardSub = null;
    if (oldId != null && oldId != newId) {
      _registry.close(oldId);
    }
    _guardId = newId;
    if (oldId != newId) _registry.open(newId);
    _provider = _routeProvider;
    _mode = .read;
    _dirty = false;
    _saveStatus = 'idle';
    _lastSavedAt = null;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    _elapsed.value = 0;
    _activeHeading.value = -1;
    _syncEditing();
    if (widget.startInEdit) {
      unawaited(_enterEdit(focus: widget.diaryId == null));
    }
  }

  // 编辑中的日记不做语义索引，退出编辑后再排空
  void _syncEditing() {
    final id = _mode == .edit ? _guardId : null;
    if (id == _editingId) return;
    final registry = _registry;
    if (_editingId case final previous?) {
      registry.setEditing(previous, editing: false, token: this);
    }
    if (id != null) registry.setEditing(id, editing: true, token: this);
    _editingId = id;
  }

  Future<void> _applyExternalSwap(String id, int revision) async {
    if (!_active || revision != _routeRevision) return;
    await _editorController.flush();
    if (!_active || revision != _routeRevision) return;
    if (_dirty) unawaited(_notifier.autoSave());
    setState(() {
      _hops.reset(id);
      _hopTarget = null;
      _onDiaryChanged(id);
    });
    final target = await ref
        .read(diaryRepositoryProvider)
        .getDiaryByBusinessId(id);
    if (!_active ||
        widget.diaryId != id ||
        revision != _routeRevision ||
        target == null) {
      return;
    }
    setState(() => _hopTarget = target);
    _shownContent = target.content;
    await _editorController.swapDocument(
      content: target.content,
      contentText: target.contentText,
    );
  }

  Future<void> _reloadMedia(Diary diary) async {
    if (!_active ||
        _mode != .edit ||
        diary.id != (_hopTarget?.id ?? _guardId)) {
      return;
    }
    if (diary.content == _shownContent) return;
    // A concurrent change must not be discarded or allow a referenced
    // original to be deleted during optimization.
    if (_dirty) throw StateError('Diary changed during media update');
    if (_hopTarget?.id == diary.id) setState(() => _hopTarget = diary);
    _shownContent = diary.content;
    await _editorController.swapDocument(
      content: diary.content,
      contentText: diary.contentText,
      scrollY: _editorController.getScrollY(),
    );
  }

  void _followExternalEdit(Diary diary) {
    final targetId = _hopTarget?.id ?? _guardId;
    if (!_active || _mode != .read || diary.id != targetId) return;
    if (diary.content == _shownContent) return;
    if (_hopTarget?.id == diary.id) {
      setState(() => _hopTarget = diary);
    }
    _shownContent = diary.content;
    unawaited(
      _editorController.swapDocument(
        content: diary.content,
        contentText: diary.contentText,
      ),
    );
  }

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  @override
  void dispose() {
    moodiaryRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _unregisterMedia();
    _unregisterFlush();
    _activeHeading.dispose();
    _headings.dispose();
    _characterCount.dispose();
    _autoSaveTimer?.cancel();
    _writingTimer?.cancel();
    _elapsed.dispose();
    _linksDebounce?.cancel();
    _linksSub?.cancel();
    final guardSub = _guardSub;
    final guardId = _guardId;
    final editingId = _editingId;
    // ignore: discarded_futures
    () async {
      try {
        if (_dirty) await _notifier.autoSave(finalEdit: _exitEdit);
      } finally {
        guardSub?.close();
        if (guardId != null) _registry.close(guardId);
        if (editingId != null) {
          _registry.setEditing(editingId, editing: false, token: this);
        }
      }
    }();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final shouldFlush =
        state == .paused || state == .inactive || state == .hidden;
    if (shouldFlush) unawaited(_flushOnBackground());
  }

  Future<void> _flushOnBackground() async {
    await _editorController.flush();
    if (_dirty) await _flushAutoSave();
  }

  void _onContentChanged(String content, String plain) {
    _shownContent = content;
    _markDirty();
    if (!_active) {
      // 树销毁阶段不能改 state，暂存末次快照交由 dispose 落盘
      _exitEdit = (content: content, contentText: plain);
      return;
    }
    _notifier.changeContent(content, contentText: plain);
    _scheduleAutoSave();
  }

  void _markDirty() {
    _registry.markEdited();
    _dirty = true;
    _editRevision++;
  }

  void _scheduleAutoSave() {
    if (!_active || _mode != .edit) return;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(_autoSaveDebounce, _flushAutoSave);
  }

  Future<void> _flushAutoSave() async {
    if (!_active) return;
    final notifier = _notifier;
    setState(() => _saveStatus = 'saving');
    while (true) {
      _autoSaveTimer?.cancel();
      _autoSaveTimer = null;
      final revision = _editRevision;
      final result = await notifier.autoSave();
      if (!_active || !identical(notifier, _notifier)) return;
      final ok = result == .saved;
      if (ok && revision != _editRevision) continue;
      if (ok) _dirty = false;
      setState(() {
        _saveStatus = ok ? 'saved' : 'failed';
        if (ok) _lastSavedAt = DateTime.now();
      });
      if (ok) {
        unawaited(_maybeAutoFill());
      }
      return;
    }
  }

  Future<void> _onPickDate(Diary current, BuildContext anchor) async {
    final picked = await _editorController.withInputSuspended(() async {
      if (!mounted) return null;
      return MDatePicker.show(
        context,
        anchor: anchor.mounted ? .widget(anchor) : null,
        initial: current.time.toLocal(),
        first: DateTime(1949, 10, 1),
        last: .now(),
      );
    });
    if (picked == null || !mounted) return;
    ref.read(_provider.notifier).changeDate(picked);
    _markDirty();
    _scheduleAutoSave();
  }

  Future<void> _onPickTime(Diary current, BuildContext anchor) async {
    final picked = await _editorController.withInputSuspended(() async {
      if (!mounted) return null;
      return MTimePicker.show(
        context,
        anchor: anchor.mounted ? .widget(anchor) : null,
        hour: current.time.toLocal().hour,
        minute: current.time.toLocal().minute,
      );
    });
    if (picked == null || !mounted) return;
    ref.read(_provider.notifier).changeTime(picked);
    _markDirty();
    _scheduleAutoSave();
  }

  Future<void> _onPickCategory(Diary current) async {
    final (picked, category) = await _editorController.withInputSuspended(
      () => CategoryPickerSheet.show(
        context: context,
        currentCategoryId: current.categoryId,
      ),
    );
    if (!picked || !mounted) return;
    ref.read(_provider.notifier).changeCategory(category?.id);
    _markDirty();
    _scheduleAutoSave();
  }

  Future<void> _onAddTag() async {
    final before = ref.read(_provider).value;
    if (before == null) return;
    final ids = await _editorController.withInputSuspended(
      () => TagPickerSheet.show(context, tagIds: before.tagIds),
    );
    if (ids == null || !mounted) return;
    final current = ref.read(_provider).value;
    if (current == null ||
        current.id != before.id ||
        !listEquals(current.tagIds, before.tagIds)) {
      return;
    }
    ref.read(_provider.notifier).changeTags(ids);
    _markDirty();
    _scheduleAutoSave();
  }

  void _onRemoveTag(String name) {
    final current = ref.read(_provider).value;
    if (current == null) return;
    final matches = tagIdsWithName(
      current.tagIds,
      ref.read(tagsByIdProvider).value ?? const {},
      name,
    ).toSet();
    final next = current.tagIds.where((id) => !matches.contains(id)).toList();
    ref.read(_provider.notifier).changeTags(next);
    _markDirty();
    _scheduleAutoSave();
  }

  void _onChangeMood(DiaryMood? mood) {
    ref.read(_provider.notifier).changeMood(mood);
    _markDirty();
    _scheduleAutoSave();
  }

  void _onChangeWeather(String code) {
    final option = ManualWeather.fromCode(code);
    if (option == null) return;
    _weatherTouched = true;
    ref
        .read(_provider.notifier)
        .changeWeather(
          DiaryWeather(icon: option.code, text: option.label(context)),
        );
    _markDirty();
    _scheduleAutoSave();
  }

  void _onClearWeather() {
    _weatherTouched = true;
    ref.read(_provider.notifier).changeWeather(null);
    _markDirty();
    _scheduleAutoSave();
  }

  Future<void> _onFetchWeather() async {
    final active = _editingCheck();
    _weatherTouched = true;
    final result = await ref
        .read(_provider.notifier)
        .fetchWeather(context, canApply: active);
    if (!mounted || !active()) return;
    final weather = result.weather;
    if (weather == null) {
      toast.error(message: _geoFailureMessage(result.failure, weather: true));
      return;
    }
    toast.success(
      message: l10n.diary.weatherFetched(weather: weather.displayText),
    );
    _markDirty();
    _scheduleAutoSave();
  }

  Future<void> _onFetchPosition() async {
    final active = _editingCheck();
    _placeTouched = true;
    final result = await ref
        .read(_provider.notifier)
        .fetchPosition(context, canApply: active);
    if (!mounted || !active()) return;
    if (result.place == null) {
      toast.error(message: _geoFailureMessage(result.failure));
      return;
    }
    _markDirty();
    _scheduleAutoSave();
  }

  Future<void> _onLocateForPlaces() async {
    final active = _editingCheck();
    final located = await ref.read(_provider.notifier).locate();
    final fix = located.coords;
    if (!mounted || !active() || fix == null) return;
    setState(() => _fix = fix);
  }

  void _onPickPlace(String id) {
    final places = ref.read(orderedPlacesProvider).value ?? const <Place>[];
    if (!places.any((p) => p.id == id)) return;
    _placeTouched = true;
    ref.read(_provider.notifier).changePlace(id);
    _markDirty();
    _scheduleAutoSave();
  }

  void _onClearPosition() {
    _placeTouched = true;
    ref.read(_provider.notifier).changePlace(null);
    _markDirty();
    _scheduleAutoSave();
  }

  Future<void> _onNewPlace() async {
    final active = _editingCheck();
    _placeTouched = true;
    final fix = _fix;
    final saved = await _editorController.withInputSuspended(
      () => showPlaceEditor(
        context,
        ref,
        latitude: fix?.latitude,
        longitude: fix?.longitude,
      ),
    );
    if (saved == null || !mounted || !active()) return;
    ref.read(_provider.notifier).changePlace(saved.id);
    _markDirty();
    _scheduleAutoSave();
  }

  String _geoFailureMessage(GeoFailure? failure, {bool weather = false}) =>
      switch (failure) {
        .notConfigured => l10n.diary.qweatherNotConfigured,
        .permissionDenied => l10n.diary.positionPermissionDenied,
        .permissionDeniedForever => l10n.diary.positionPermissionForever,
        .serviceOff => l10n.diary.positionServiceOff,
        _ => weather ? l10n.diary.weatherFailed : l10n.diary.positionFailed,
      };

  int _editSession = 0;
  bool Function() _editingCheck() {
    final session = _editSession;
    final provider = _provider;
    final revision = _routeRevision;
    return () =>
        mounted &&
        _mode == .edit &&
        provider == _provider &&
        revision == _routeRevision &&
        session == _editSession;
  }

  Future<void> _maybeAutoFill() async {
    if (_mode != .edit) return;
    final active = _editingCheck();
    if (_autoFillTried || widget.diaryId != null) return;
    final current = ref.read(_provider).value;
    if (current == null) return;
    final wantPlace =
        MoodiaryKVs.autoNearestPlace.get() == true && _placeUntouched;
    final wantApi = MoodiaryKVs.autoPosition.get() == true && _placeUntouched;
    final wantWeather =
        MoodiaryKVs.autoWeather.get() == true && _weatherUntouched;
    if (!wantPlace && !wantApi && !wantWeather) return;
    final qweatherReady =
        (wantApi || wantWeather) && await qweatherCredentials() != null;
    if (!mounted || !active()) return;
    if (!wantPlace && !qweatherReady) return;
    _autoFillTried = true;
    final notifier = ref.read(_provider.notifier);
    final located = await notifier.locate();
    final fix = located.coords;
    if (!mounted || !active() || fix == null) return;
    _fix = fix;
    var changed = false;
    if (wantPlace && _placeUntouched) {
      final places = ref.read(orderedPlacesProvider).value ?? const <Place>[];
      final hit = places.matchAt(fix.latitude, fix.longitude);
      if (hit != null) {
        notifier.changePlace(hit.id);
        changed = true;
      }
    }
    if (wantApi && qweatherReady && !changed && _placeUntouched) {
      final result = await notifier.fetchPosition(
        context,
        coords: fix,
        onlyIfUnset: true,
        canApply: active,
      );
      if (!mounted || !active()) return;
      changed = result.place != null && _placeUntouched;
    }
    if (wantWeather && qweatherReady && _weatherUntouched) {
      final result = await notifier.fetchWeather(
        context,
        coords: fix,
        onlyIfUnset: true,
        canApply: active,
      );
      if (!mounted || !active()) return;
      changed = changed || (result.weather != null && _weatherUntouched);
    }
    if (!changed) return;
    _markDirty();
    if (_mode == .edit) {
      _scheduleAutoSave();
    } else {
      unawaited(_flushAutoSave());
    }
  }

  bool get _placeUntouched =>
      !_placeTouched && ref.read(_provider).value?.placeId == null;

  bool get _weatherUntouched =>
      !_weatherTouched && ref.read(_provider).value?.weather == null;

  @override
  Widget build(BuildContext context) {
    ref.listen(categoryControllerProvider, (_, _) {});
    ref.listen(orderedPlacesProvider, (_, _) {});
    final editAsync = ref.watch(_provider);
    _notifier = ref.read(_provider.notifier);
    if (_hopTarget case final target?
        when target.id == widget.diaryId && editAsync.value?.id == target.id) {
      _hopTarget = null;
    }
    final diary = _hopTarget ?? editAsync.value;
    if (diary == null) _statusBarMounted = false;
    if (widget.desktopPaneBuilder case final desktopBuilder?) {
      final editable =
          _mode == .edit &&
          (diary == null || DiaryType.fromValue(diary.type).isEditable);
      final body = diary != null
          ? _buildBody(diary, desktopPane: true)
          : editAsync.buildLoading(
              loading: () => const SizedBox.shrink(),
              data: (d) => _buildBody(d, desktopPane: true),
            );
      final data = (
        diary: diary,
        controller: _editorController,
        editing: editable,
        saveStatus: _saveStatus,
        lastSavedAt:
            _lastSavedAt ??
            (_notifier.isPersisted ? diary?.lastModified : null),
        characterCount: _characterCount,
        elapsed: _elapsed,
        incoming: _inLinks.length,
        outgoing: _outLinks.length,
        onNewPlace: _onNewPlace,
        onPickDate: diary == null ? null : (a) => _onPickDate(diary, a),
        onPickTime: diary == null ? null : (a) => _onPickTime(diary, a),
        onPickCategory: diary == null ? null : () => _onPickCategory(diary),
        onAddTag: diary == null ? null : _onAddTag,
        onChangeMood: _onChangeMood,
        onChangeWeather: _onChangeWeather,
        onClearWeather: _onClearWeather,
        onPickPlace: _onPickPlace,
        onClearPosition: _onClearPosition,
      );
      return desktopBuilder(data, body);
    }
    final panel = _editorController.panel;
    final page = ListenableBuilder(
      listenable: panel,
      builder: (context, child) => PopScope(
        canPop: _hops.atRoot && !_editorController.panelOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_editorController.panelOpen) {
            panel.hide();
          } else {
            _goHistory(-1);
          }
        },
        child: child!,
      ),
      child: ValueListenableBuilder<List<({int level, String text})>>(
        valueListenable: _headings,
        child: diary != null
            ? SafeArea(bottom: false, child: _buildBody(diary))
            : editAsync.buildLoading(
                loading: () => const SizedBox.shrink(),
                data: (d) => SafeArea(bottom: false, child: _buildBody(d)),
              ),
        builder: (context, headings, body) => MScaffold(
          key: _scaffoldKey,
          avoidKeyboard: false,
          appBar: MAppBar(
            leadingWidth: _hops.length > 1 ? 144 : null,
            leading: _hops.length > 1
                ? Row(
                    children: [
                      MIconButton(
                        tooltip: context.l10n.diary.home,
                        icon: const Icon(LucideIcons.house),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      MIconButton(
                        tooltip: context.l10n.diary.goBack,
                        icon: const Icon(LucideIcons.arrowLeft),
                        onPressed: _hops.atRoot ? null : () => _goHistory(-1),
                      ),
                      MIconButton(
                        tooltip: context.l10n.diary.goForward,
                        icon: const Icon(LucideIcons.arrowRight),
                        onPressed: _hops.peek(1) == null
                            ? null
                            : () => _goHistory(1),
                      ),
                    ],
                  )
                : null,
            actions: [
              if (diary != null && _mode == .edit) ...[
                ValueListenableBuilder(
                  valueListenable: _editorController.state,
                  builder: (context, state, _) => Row(
                    mainAxisSize: .min,
                    children: [
                      MIconButton(
                        tooltip: context.l10n.editor.toolbar.undo,
                        icon: const Icon(LucideIcons.undo2),
                        onPressed: state.canUndo
                            ? () => _editorController.exec(.undo)
                            : null,
                      ),
                      MIconButton(
                        tooltip: context.l10n.editor.toolbar.redo,
                        icon: const Icon(LucideIcons.redo2),
                        onPressed: state.canRedo
                            ? () => _editorController.exec(.redo)
                            : null,
                      ),
                    ],
                  ),
                ),
                MIconButton(
                  tooltip: context.l10n.editor.toolbar.find,
                  icon: const Icon(LucideIcons.search),
                  onPressed: _editorController.openSearch,
                ),
                Padding(
                  padding: const .only(left: 4, right: 8),
                  child: MCircleButton(
                    tooltip: context.l10n.common.save,
                    tone: .plain,
                    iconSize: 20,
                    icon: const Icon(LucideIcons.check),
                    onPressed: _saveAndExit,
                  ),
                ),
              ],
              if (diary != null &&
                  _mode == .read &&
                  DiaryType.fromValue(diary.type).isEditable)
                MIconButton(
                  tooltip: context.l10n.diary.edit,
                  icon: const Icon(LucideIcons.squarePen),
                  onPressed: _enterEdit,
                ),
              if (diary != null && _mode == .read) ...[
                ValueListenableBuilder<bool>(
                  valueListenable: MoodiaryKVs.assistantEnabled.getNotifier(),
                  builder: (context, enabled, child) =>
                      enabled ? child! : const SizedBox.shrink(),
                  child: MIconButton(
                    tooltip: context.l10n.diary.askAssistant,
                    icon: const Icon(LucideIcons.botMessageSquare),
                    onPressed: () =>
                        AssistantConversationRoute(citedDiaryId: diary.id)
                            .push(context),
                  ),
                ),
                Builder(
                  builder: (buttonContext) => MIconButton(
                    tooltip: context.l10n.diary.share,
                    icon: const Icon(LucideIcons.share),
                    onPressed: () => ref.read(diaryShareHandlerProvider)(
                      buttonContext,
                      diary.id,
                    ),
                  ),
                ),
              ],
              if (headings.isNotEmpty)
                MIconButton(
                  tooltip: context.l10n.diary.outline,
                  icon: const Icon(LucideIcons.tableOfContents),
                  onPressed: () {
                    _editorController.panel.hide();
                    _scaffoldKey.currentState?.openEndPanel();
                  },
                ),
            ],
          ),
          endPanel: headings.isEmpty
              ? null
              : MSidePanel(
                  child: _TocDrawer(
                    headings: headings,
                    activeHeading: _activeHeading,
                    onTap: (i) => _editorController.scrollToHeading(i),
                  ),
                ),
          body: body!,
        ),
      ),
    );
    return widget.paneBuilder?.call(
          diary,
          _editorController,
          _mode == .edit,
          page,
        ) ??
        page;
  }

  static String _fmtDuration(int totalSec) {
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Widget _statusBar() {
    final typo = context.theme.typography;
    final showWords = MoodiaryKVs.showWordCount.get() ?? true;
    final showTime = MoodiaryKVs.showWritingTime.get() ?? true;
    final stats = <Widget>[
      if (showWords)
        ValueListenableBuilder<int?>(
          valueListenable: _characterCount,
          builder: (context, count, _) => Opacity(
            opacity: count == null ? 0 : 1,
            child: _pillSeg(
              LucideIcons.text,
              context.l10n.diary.wordCount(count: count ?? 0),
              typo.bodySmall.textMuted,
            ),
          ),
        ),
      if (showTime)
        ValueListenableBuilder<int>(
          valueListenable: _elapsed,
          builder: (_, sec, _) => _pillSeg(
            LucideIcons.timer,
            _fmtDuration(sec),
            typo.bodySmall.textMuted,
          ),
        ),
    ];
    return Row(
      children: [
        for (final (i, seg) in stats.indexed) ...[
          if (i > 0) Text(' · ', style: typo.bodySmall.textMuted),
          seg,
        ],
        const Spacer(),
        _saveSeg(),
      ],
    );
  }

  Widget _pillSeg(IconData icon, String text, TextStyle style) {
    return Row(
      mainAxisSize: .min,
      children: [
        Icon(icon, size: 14, color: style.color),
        const SizedBox(width: 4),
        Text(
          text,
          style: style.copyWith(fontFeatures: const [.tabularFigures()]),
        ),
      ],
    );
  }

  Widget _saveSeg() {
    final typo = context.theme.typography;
    switch (_saveStatus) {
      case 'saving':
        return Row(
          mainAxisSize: .min,
          children: [
            const MSpinner(size: MSpinner.xs),
            const SizedBox(width: 4),
            Text(context.l10n.diary.saving, style: typo.bodySmall.textMuted),
          ],
        );
      case 'saved':
        return _pillSeg(
          LucideIcons.circleCheck,
          context.l10n.diary.saved,
          typo.bodySmall.textMuted,
        );
      case 'failed':
        return _pillSeg(
          LucideIcons.circleAlert,
          context.l10n.diary.unsaved,
          typo.bodySmall.dangerText,
        );
      default:
        return _pillSeg(
          LucideIcons.cloudCheck,
          context.l10n.diary.autoSaved,
          typo.bodySmall.textMuted,
        );
    }
  }

  bool _entering = false;
  Future<void> _enterEdit({bool focus = true}) async {
    if (_entering || _mode == .edit) return;
    _entering = true;
    final provider = _provider;
    final registry = _registry;
    String? id;
    try {
      final Diary diary;
      try {
        diary = ref.read(provider).value ?? await ref.read(provider.future);
      } catch (_) {
        return;
      }
      if (!mounted || _provider != provider) return;
      id = diary.id;
      final waiting = registry.beginEditing(id, this);
      if (waiting != null) await waiting;
      if (!mounted || _provider != provider) return;
      final controller = ref.read(provider.notifier);
      final fresh = controller.isPersisted
          ? await controller.reloadForEditing()
          : diary;
      if (fresh == null || !mounted || _provider != provider) return;
      if (_shownContent != fresh.content && _shownContent != null) {
        await _editorController.swapDocument(
          content: fresh.content,
          contentText: fresh.contentText,
        );
        if (!mounted || _provider != provider) return;
      }
      _shownContent = fresh.content;
      setState(() {
        _editSession++;
        _mode = .edit;
        if (_hopTarget != null) _hopTarget = fresh;
      });
      _editingId = id;
      if (focus) _editorController.focusWhenReady();
    } finally {
      _entering = false;
      if (id != null && _editingId != id) {
        registry.setEditing(id, editing: false, token: this);
      }
    }
  }

  Future<void> _saveAndExit() async {
    await _editorController.flush();
    if (_dirty) {
      do {
        await _flushAutoSave();
        if (!mounted) return;
        if (_saveStatus != 'saved') {
          toast.error(message: l10n.diary.saveFailed);
          return;
        }
      } while (_dirty);
      if (_notifier.isPersisted) {
        toast.success(message: l10n.diary.saved);
      }
    }
    if (!mounted) return;
    _editorController.panel.hide();
    setState(() => _mode = .read);
    _syncEditing();
    unawaited(_loadLinks());
  }

  Widget _buildBody(Diary diary, {bool desktopPane = false}) {
    if ((_mode == .read && !_entering) || desktopPane) {
      _ensureLinksLoaded(diary.id);
    }
    if ((_mode == .edit || desktopPane) &&
        !_statusBarMounted &&
        _characterCount.value == null &&
        diary.contentText.length < 24 * 1024) {
      _characterCount.value = TiptapContent.countCharacters(diary.contentText);
    }
    _statusBarMounted = _mode == .edit;
    _shownContent ??= diary.content;
    final tags = diary.tagIds.isEmpty
        ? const <({String id, String name})>[]
        : resolveTagNames(
            diary.tagIds,
            ref.watch(tagsByIdProvider).value ?? const {},
          );
    final references = ref.watch(
      diaryMetaReferencesProvider(
        categoryId: diary.categoryId,
        placeId: diary.placeId,
      ),
    );
    return EditorBody(
      key: const ValueKey('diary-editor'),
      type: .fromValue(diary.type),
      initialContent: diary.content,
      initialContentText: diary.contentText,
      onMetadataChanged: (metadata) {
        if (!mounted) return;
        final List<({int level, String text})> headings =
            DiaryType.fromValue(diary.type) == .richText
            ? const []
            : metadata.headings;
        if (!listEquals(_headings.value, headings)) _headings.value = headings;
        _characterCount.value = metadata.contentTextCharacterCount;
      },
      editable: _mode == .edit,
      onChanged: _onContentChanged,
      editorController: _editorController,
      onActiveHeadingChanged: (i) => _activeHeading.value = i,
      onOpenDiaryLink: _openLinkedDiary,
      metaJson: _metaJson(diary, references, [
        for (final tag in tags) tag.name,
      ]),
      metaReady: references.ready,
      linksJson: _linksJson(),
      onPickDate: (anchor) => _onPickDate(diary, anchor),
      onPickTime: (anchor) => _onPickTime(diary, anchor),
      onPickCategory: () => _onPickCategory(diary),
      onAddTag: _onAddTag,
      onRemoveTag: (index) {
        if (index >= 0 && index < tags.length) _onRemoveTag(tags[index].name);
      },
      onChangeMood: _onChangeMoodName,
      onChangeWeather: _onChangeWeather,
      onClearWeather: _onClearWeather,
      onFetchWeather: _onFetchWeather,
      onFetchPosition: _onFetchPosition,
      onLocateForPlaces: _onLocateForPlaces,
      onPickPlace: _onPickPlace,
      onNewPlace: _onNewPlace,
      onManagePlaces: () => _editorController.withInputSuspended(
        () => const PlaceManagerRoute().push<void>(context),
      ),
      onClearPosition: _onClearPosition,
      onOpenGraph: () => _editorController.withInputSuspended(
        () => DiaryGraphRoute(diaryId: diary.id).push<void>(context),
      ),
      statusBar: desktopPane ? null : (_mode == .edit ? _statusBar() : null),
      showBottomToolbar: !desktopPane,
      compactHeader: desktopPane,
    );
  }

  void _onChangeMoodName(String name) {
    final mood = DiaryMood.fromName(name);
    if (mood == null && name.isNotEmpty) return;
    _onChangeMood(mood);
  }

  String _metaJson(
    Diary diary,
    DiaryMetaReferences references,
    List<String> tagNames,
  ) {
    final weather = diary.weather;
    final categoryLabel = references.category?.categoryName;
    final qweatherHost = MoodiaryKVs.qweatherApiHost.get();
    final qweatherKey = ref
        .watch(secretKvProvider(MoodiarySecureKVs.qweatherKey))
        .value;
    final qweatherReady =
        (qweatherHost?.isNotEmpty ?? false) &&
        (qweatherKey?.isNotEmpty ?? false);
    final places = references.places;
    final place = references.place;
    final fix = _fix;
    final placeRows = [
      for (final p in places)
        (
          place: p,
          meters: fix == null
              ? null
              : distanceMeters(
                  fix.latitude,
                  fix.longitude,
                  p.latitude,
                  p.longitude,
                ),
        ),
    ];
    if (fix != null) {
      placeRows.sort((a, b) => a.meters!.compareTo(b.meters!));
    }
    return jsonEncode({
      'dateText':
          widget.editorDateFormat?.call(diary.time) ??
          TimeFormat.anchorDate(diary.time),
      'subText': TimeFormat.weekdayTimeHms(diary.time),
      'mood': diary.mood?.name,
      'moods': [
        for (final mood in DiaryMood.values)
          {
            'value': mood.name,
            'label': mood.label(context),
            'color': _hexColor(mood.colorOf(context)),
            'onColor': _hexColor(mood.onColorOf(context)),
          },
      ],
      'category': categoryLabel,
      'weather': weather == null
          ? null
          : {'icon': weather.icon, 'text': weather.displayText},
      'weatherOptions': [
        for (final w in ManualWeather.values)
          {'code': w.code, 'label': w.label(context)},
      ],
      'weatherAutoLabel': qweatherReady ? context.l10n.diary.weatherAuto : null,
      'weatherClearLabel': context.l10n.diary.weatherClear,
      'position': place?.name,
      'positionId': place?.id,
      'places': [
        for (final row in placeRows)
          {
            'id': row.place.id,
            'name': row.place.name,
            'icon': row.place.icon ?? 'map-pin',
            'distance': row.meters == null
                ? null
                : formatDistance(context, row.meters!),
          },
      ],
      'positionAutoLabel': qweatherReady
          ? context.l10n.diary.positionAuto
          : null,
      'positionNewPlaceLabel': context.l10n.diary.positionNewPlace,
      'positionManageLabel': context.l10n.diary.positionManagePlaces,
      'positionClearLabel': context.l10n.diary.positionClear,
      'tags': tagNames,
      'deleteLabel': context.l10n.common.delete,
    });
  }

  static String _hexColor(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  String _linksJson() {
    Map<String, dynamic> item(Diary d) {
      final snippet = diarySnippet(d.contentText, maxChars: 48);
      final date = TimeFormat.longDate(d.time);
      return {
        'id': d.id,
        'title': snippet.isEmpty ? date : snippet,
        if (snippet.isNotEmpty) 'subtitle': date,
      };
    }

    return jsonEncode({
      'title': context.l10n.diary.graphLinks,
      'outgoingLabel': context.l10n.diary.graphOutgoing,
      'incomingLabel': context.l10n.diary.graphIncoming,
      'graphTip': context.l10n.diary.graphLocal,
      'outgoing': [for (final d in _outLinks) item(d)],
      'incoming': [for (final d in _inLinks) item(d)],
    });
  }

  void _ensureLinksLoaded(String id) {
    if (_linksFor == id) return;
    _linksFor = id;
    unawaited(_loadLinks());
  }

  Future<void> _loadLinks() async {
    final id = _linksFor;
    if (id == null) return;
    final token = ++_linksToken;
    final repo = ref.read(diaryRepositoryProvider);
    final results = await Future.wait([
      repo.getForwardLinks(id),
      repo.getBacklinks(id),
    ]);
    if (!mounted || token != _linksToken) return;
    if (_outLinks.isEmpty &&
        _inLinks.isEmpty &&
        results[0].isEmpty &&
        results[1].isEmpty) {
      return;
    }
    setState(() {
      _outLinks = results[0];
      _inLinks = results[1];
    });
  }

  Future<void> _openLinkedDiary(String id) async {
    if (_hopping) return;
    if (id == _guardId) return;
    if (widget.onOpenDiary case final open?) {
      open(id);
      return;
    }
    _hopping = true;
    try {
      final target = await ref
          .read(diaryRepositoryProvider)
          .getDiaryByBusinessId(id);
      if (!mounted) return;
      if (target == null) {
        toast.error(message: context.l10n.diary.linkNotFound);
        return;
      }
      await _hopTo(target);
    } finally {
      _hopping = false;
    }
  }

  Future<void> _hopTo(Diary target) async {
    if (!await _flushBeforeHop()) return;
    if (_hops.isEmpty) {
      final seedId = _guardId;
      if (seedId == null) return;
      _hops.reset(seedId);
    }
    _hops.current?.scrollY = _editorController.getScrollY();
    if (!mounted) return;
    _hops.push(target.id);
    await _showEntry(target, scrollY: 0);
  }

  Future<void> _goHistory(int delta) async {
    if (_hopping) return;
    _hopping = true;
    try {
      if (!await _flushBeforeHop()) return;
      _hops.current?.scrollY = _editorController.getScrollY();
      if (!mounted) return;
      while (true) {
        final entry = _hops.peek(delta);
        if (entry == null) return;
        final target = await ref
            .read(diaryRepositoryProvider)
            .getDiaryByBusinessId(entry.diaryId);
        if (!mounted) return;
        if (target == null) {
          _hops.dropNext(delta);
          continue;
        }
        _hops.move(delta);
        await _showEntry(target, scrollY: entry.scrollY);
        return;
      }
    } finally {
      _hopping = false;
    }
  }

  Future<bool> _flushBeforeHop() async {
    await _editorController.flush();
    while (_dirty) {
      await _flushAutoSave();
      if (!mounted) return false;
      if (_saveStatus == 'failed') {
        toast.error(message: l10n.diary.saveFailed);
        return false;
      }
    }
    return true;
  }

  Future<void> _showEntry(Diary target, {required double scrollY}) async {
    setState(() {
      _mode = .read;
      _hopTarget = target;
    });
    _syncEditing();
    _shownContent = target.content;
    await _editorController.swapDocument(
      content: target.content,
      contentText: target.contentText,
      scrollY: scrollY,
    );
    if (!mounted) return;
    _selfReplace = true;
    DiaryRoute(diaryId: target.id).replace(context);
  }
}

class _TocDrawer extends StatelessWidget {
  final List<({int level, String text})> headings;
  final ValueNotifier<int> activeHeading;
  final ValueChanged<int> onTap;

  const _TocDrawer({
    required this.headings,
    required this.activeHeading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final typo = context.theme.typography;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Padding(
          padding: const .fromLTRB(20, 20, 20, 12),
          child: Row(
            children: [
              Icon(
                LucideIcons.tableOfContents,
                size: 20,
                color: colors.textMuted,
              ),
              const SizedBox(width: 10),
              Text(
                context.l10n.diary.outline,
                style: typo.titleMedium.emphasized.text,
              ),
              const Spacer(),
              MTag(label: '${headings.length}'),
            ],
          ),
        ),
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: activeHeading,
            builder: (context, active, _) {
              return ListView.builder(
                padding: const .fromLTRB(8, 4, 8, 16),
                itemCount: headings.length,
                itemBuilder: (context, i) {
                  final h = headings[i];
                  final isActive = active == i;
                  final label = h.text.trim().isEmpty ? 'H${h.level}' : h.text;
                  final level1 = h.level <= 1;
                  final base = level1 ? typo.bodyMedium : typo.bodySmall;
                  final weighted = (isActive || level1)
                      ? base.emphasized
                      : base;
                  final labelStyle =
                      (isActive ? weighted.onSelected : weighted.text).copyWith(
                        height: 1.3,
                      );
                  final itemRadius = BorderRadius.circular(
                    MuiRadius.forHeight(44),
                  );
                  return Padding(
                    padding: .only(
                      left: (h.level - 1) * 14.0,
                      top: 1,
                      bottom: 1,
                    ),
                    child: MInkWell(
                      borderRadius: itemRadius,
                      onTap: () {
                        onTap(i);
                        MSidePanel.close(context);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                        padding: const .symmetric(horizontal: 12, vertical: 10),
                        decoration: MuiShape.decoration(
                          color: isActive ? colors.selected : null,
                          borderRadius: itemRadius,
                        ),
                        child: Row(
                          children: [
                            if (h.level > 1) ...[
                              Container(
                                width: 5,
                                height: 5,
                                margin: const .only(right: 10),
                                decoration: BoxDecoration(
                                  shape: .circle,
                                  color: isActive
                                      ? colors.onSelected
                                      : colors.textMuted.withValues(alpha: 0.5),
                                ),
                              ),
                            ],
                            Expanded(
                              child: Text(
                                label,
                                maxLines: 2,
                                overflow: .ellipsis,
                                style: labelStyle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
