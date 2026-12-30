import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import 'diary_edit_session.dart';
import 'diary_editor_view.dart';
import 'diary_metadata_controller.dart';
import 'hop_history.dart';

class MobileDiaryPage extends ConsumerStatefulWidget {
  final String? diaryId;

  final String? initialCategoryId;

  final bool startInEdit;

  const MobileDiaryPage({
    super.key,
    this.diaryId,
    this.initialCategoryId,
    this.startInEdit = false,
  });

  factory MobileDiaryPage.fromRoute(GoRouterState state) => MobileDiaryPage(
    diaryId: state.params['diary_id'] as String?,
    initialCategoryId: state.params['category_id'] as String?,
    startInEdit: state.params['edit'] as bool? ?? false,
  );

  @override
  ConsumerState<MobileDiaryPage> createState() => _MobileDiaryPageState();
}

class _MobileDiaryPageState extends ConsumerState<MobileDiaryPage>
    with RouteAware {
  late DiaryEditSession _session;
  late DiaryMetadataController _metadata;
  InputSuspension? _routeSuspension;
  var _hops = HopHistory();
  bool _navigating = false;
  bool _swapping = false;
  bool get _busy => _navigating || _swapping || _popping;
  bool _popping = false;
  bool _draining = false;
  bool get _hasPendingMedia => _editorController.hasPendingMedia;
  bool _selfReplace = false;
  int _routeRevision = 0;
  Diary? _hopTarget;

  final _scaffoldKey = GlobalKey<MScaffoldState>();
  late final _editorController = MoodiaryEditorController(
    canRecord: () => !_busy && _session.active && _session.editing,
  );
  final _stats = DiaryEditorStats();

  @override
  void initState() {
    super.initState();

    _editorController.photos.addListener(_syncPopGuard);
    _editorController.recording.addListener(_syncPopGuard);
    if (widget.diaryId case final id?) _hops.reset(id);
    _startSession();
  }

  void _startSession() {
    _session = DiaryEditSession(
      ProviderScope.containerOf(context, listen: false),
      diaryId: widget.diaryId,
      initialCategoryId: widget.initialCategoryId,
      editor: _editorController,
      shouldCount: () => true,
      onDocumentChanged: (diary) {
        if (_hopTarget?.id == diary.id && !identical(_hopTarget, diary)) {
          setState(() => _hopTarget = diary);
        }
      },
    )..addListener(_changed);
    _metadata = DiaryMetadataController(_session);
    if (widget.startInEdit) {
      unawaited(_enterEdit(focus: widget.diaryId == null));
    }
  }

  void _changed() => setState(() {});

  // Navigator.pop bypasses PopScope, but honors local route history.
  LocalHistoryEntry? _popGuard;

  void _removePopGuard() {
    final guard = _popGuard;
    _popGuard = null;
    guard?.remove();
  }

  void _syncPopGuard() {
    if (!_hasPendingMedia && !_busy) {
      _removePopGuard();
      return;
    }
    if (_popGuard != null || !mounted) return;
    final route = ModalRoute.of(context);
    if (route == null) return;
    final entry = LocalHistoryEntry(
      impliesAppBarDismissal: false,
      onRemove: () {
        if (_popGuard == null) return;
        _popGuard = null;
        unawaited(_pop());
      },
    );
    _popGuard = entry;
    route.addLocalHistoryEntry(entry);
  }

  void _pendingMediaBack() {
    if (_hops.atRoot) {
      unawaited(_pop());
    } else {
      unawaited(_goHistory(-1));
    }
  }

  double _swipe = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) moodiaryRouteObserver.subscribe(this, route);
  }

  @override
  void didPushNext() {
    if (_editorController.panel.panel == .photo) return;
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
  void didUpdateWidget(covariant MobileDiaryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diaryId == widget.diaryId) return;
    final revision = ++_routeRevision;
    _session.invalidatePendingEdits();
    final self = _selfReplace;
    _selfReplace = false;
    final newId = widget.diaryId;
    _swapping = !self;
    if (self) {
      _onDiaryChanged();
    } else {
      // A flush can update Riverpod state, so run it outside build.
      unawaited(
        Future.microtask(() async {
          try {
            await _applyExternalSwap(newId, revision);
          } finally {
            if (mounted && revision == _routeRevision) {
              _swapping = false;
              _syncPopGuard();
            }
          }
        }),
      );
    }
  }

  void _onDiaryChanged() {
    _metadata.dispose();
    _session.dispose();
    _stats.activeHeading.value = -1;
    _startSession();
    if (_hopTarget case final target?) _session.noteContent(target.content);
  }

  Future<void> _applyExternalSwap(String? id, int revision) async {
    if (!_session.active || revision != _routeRevision) return;
    final saved = await _drain(() => _session.flush(leaving: true));
    if (_editorController.recording.active) return;
    if (!saved) toast.error(message: l10n.diary.saveFailed);
    if (!_session.active || revision != _routeRevision) return;
    setState(() {
      _hops = HopHistory();
      if (id != null) _hops.reset(id);
      _hopTarget = null;
      _onDiaryChanged();
    });
    final target = id == null
        ? await ref.read(_session.provider.future)
        : await ref.read(diaryRepositoryProvider).getDiaryByBusinessId(id);
    if (!_session.active ||
        widget.diaryId != id ||
        revision != _routeRevision ||
        target == null) {
      return;
    }
    if (id != null) setState(() => _hopTarget = target);
    await _session.showDocument(target);
  }

  @override
  void activate() {
    super.activate();
    _session.activate();
  }

  @override
  void deactivate() {
    _session.deactivate();
    super.deactivate();
  }

  @override
  void dispose() {
    moodiaryRouteObserver.unsubscribe(this);
    _removePopGuard();
    _editorController.photos.dispose();
    _editorController.recording.dispose();
    _stats.dispose();
    _metadata.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(categoryControllerProvider, (_, _) {});
    ref.listen(orderedPlacesProvider, (_, _) {});
    final editAsync = ref.watch(_session.provider);
    if (_hopTarget case final target?
        when target.id == widget.diaryId && editAsync.value?.id == target.id) {
      _hopTarget = null;
    }
    final diary = _hopTarget ?? editAsync.value;
    final panel = _editorController.panel;
    final editing = diary != null && _session.editing;
    // Seed before the app bar subscribes, since it builds before the body.
    if (editing) _stats.seedCount(diary.contentText);
    final history = _hops.length > 1;
    // Leave room for a save failure even with all eight navigation and edit actions.
    final width =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    final buttonWidth = editing
        ? ((width - 64) / (history ? 8 : 6)).clamp(32.0, 44.0)
        : history
        ? ((width - 8) / 7).clamp(32.0, 48.0)
        : 48.0;
    Widget button({
      required String tooltip,
      required Icon icon,
      required VoidCallback? onPressed,
    }) => SizedBox(
      width: buttonWidth,
      child: MIconButton(tooltip: tooltip, icon: icon, onPressed: onPressed),
    );
    return ListenableBuilder(
      listenable: Listenable.merge([
        panel,
        _editorController.recording,
        _editorController.photos,
      ]),
      builder: (context, child) => PopScope(
        canPop:
            !_popping &&
            !_draining &&
            !_hasPendingMedia &&
            _hops.atRoot &&
            !_editorController.panelOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _busy) return;
          if (panel.panel == .photo) {
            _editorController.dismissTransient?.call();
          } else if (_hasPendingMedia) {
            _pendingMediaBack();
          } else if (panel.panel == .record &&
              _editorController.recording.phase == .denied) {
            panel.showPanel(.insert);
          } else if (_editorController.panelOpen) {
            panel.hide();
          } else {
            _goHistory(-1);
          }
        },
        child: Stack(
          fit: .expand,
          children: [
            AbsorbPointer(absorbing: _draining, child: child),
            // Swift's interactive transition is disabled while a pop is held.
            if (_hasPendingMedia && context.theme.platform == .iOS)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: 20,
                child: GestureDetector(
                  behavior: .translucent,
                  onHorizontalDragStart: (_) => _swipe = 0,
                  onHorizontalDragUpdate: (d) => _swipe += d.delta.dx,
                  onHorizontalDragEnd: (d) {
                    if (_swipe > width / 3 || (d.primaryVelocity ?? 0) > 700) {
                      _pendingMediaBack();
                    }
                  },
                ),
              ),
          ],
        ),
      ),
      child: ValueListenableBuilder<List<({int level, String text})>>(
        valueListenable: _stats.headings,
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
            title: editing ? _editingStats() : null,
            titleSpacing: editing ? 0 : null,
            leadingWidth: history
                ? 3 * buttonWidth
                : editing
                ? buttonWidth
                : null,
            leading: history
                ? Row(
                    children: [
                      button(
                        tooltip: context.l10n.diary.home,
                        icon: const Icon(LucideIcons.house),
                        onPressed: _pop,
                      ),
                      button(
                        tooltip: context.l10n.diary.goBack,
                        icon: const Icon(LucideIcons.arrowLeft),
                        onPressed: _hops.atRoot ? null : () => _goHistory(-1),
                      ),
                      button(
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
              if (editing) ...[
                ValueListenableBuilder(
                  valueListenable: _editorController.state,
                  builder: (context, state, _) => Row(
                    mainAxisSize: .min,
                    children: [
                      button(
                        tooltip: context.l10n.editor.toolbar.undo,
                        icon: const Icon(LucideIcons.undo2),
                        onPressed: state.canUndo
                            ? () => _editorController.exec(.undo)
                            : null,
                      ),
                      button(
                        tooltip: context.l10n.editor.toolbar.redo,
                        icon: const Icon(LucideIcons.redo2),
                        onPressed: state.canRedo
                            ? () => _editorController.exec(.redo)
                            : null,
                      ),
                    ],
                  ),
                ),
                button(
                  tooltip: context.l10n.editor.toolbar.find,
                  icon: const Icon(LucideIcons.search),
                  onPressed: _editorController.openSearch,
                ),
                SizedBox.square(
                  dimension: buttonWidth,
                  child: Center(
                    child: MCircleButton(
                      tooltip: context.l10n.common.save,
                      tone: .tonal,
                      size: (buttonWidth - 4).clamp(28, 40),
                      iconSize: 20,
                      icon: const Icon(LucideIcons.check),
                      onPressed: _saveAndExit,
                    ),
                  ),
                ),
              ],
              if (diary != null &&
                  !_session.editing &&
                  DiaryType.fromValue(diary.type).isEditable)
                button(
                  tooltip: context.l10n.diary.edit,
                  icon: const Icon(LucideIcons.squarePen),
                  onPressed: _enterEdit,
                ),
              if (diary != null && !_session.editing) ...[
                ValueListenableBuilder<bool>(
                  valueListenable: MoodiaryKVs.assistantEnabled.getNotifier(),
                  builder: (context, enabled, child) =>
                      enabled ? child! : const SizedBox.shrink(),
                  child: button(
                    tooltip: context.l10n.diary.askAssistant,
                    icon: const Icon(LucideIcons.botMessageSquare),
                    onPressed: () =>
                        AssistantConversationRoute(citedDiaryId: diary.id)
                            .push(context),
                  ),
                ),
                Builder(
                  builder: (buttonContext) => button(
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
                button(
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
                    activeHeading: _stats.activeHeading,
                    onTap: (i) => _editorController.scrollToHeading(i),
                  ),
                ),
          body: body!,
        ),
      ),
    );
  }

  Future<T> _drain<T>(Future<T> Function() action) async {
    if (!_hasPendingMedia) return action();
    if (_editorController.panelOpen) _editorController.panel.hide();
    setState(() => _draining = true);
    try {
      unawaited(_editorController.blur());
      return await action();
    } finally {
      if (mounted) setState(() => _draining = false);
    }
  }

  Future<void> _pop() async {
    if (_busy) return;
    final session = _session;
    final revision = _routeRevision;
    _popping = true;
    try {
      if (_hasPendingMedia) {
        final saved = await _drain(() => session.flush(leaving: true));
        if (_editorController.recording.active) return;
        if (!saved) {
          toast.error(message: l10n.diary.saveFailed);
          return;
        }
      }
      if (!mounted ||
          !session.active ||
          revision != _routeRevision ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      _removePopGuard();
      Navigator.of(context).pop();
    } finally {
      _popping = false;
      if (mounted) _syncPopGuard();
    }
  }

  Widget _editingStats() {
    final style = context.theme.typography.bodySmall;
    final failed = _session.saveStatus == .failed;
    final warning = Semantics(
      liveRegion: true,
      child: FittedBox(
        fit: .scaleDown,
        child: Text(context.l10n.diary.unsaved, style: style.dangerText),
      ),
    );
    return MobileRecordingChip(
      editor: _editorController,
      showStatsWhileRecording: failed,
      stats: failed
          ? warning
          : Consumer(
              builder: (context, ref, _) {
                final words = ref.watch(
                  kvValueProvider(MoodiaryKVs.showWordCount),
                );
                final time = ref.watch(
                  kvValueProvider(MoodiaryKVs.showWritingTime),
                );
                return ListenableBuilder(
                  listenable: Listenable.merge([
                    if (words) _stats.characterCount,
                    if (time) _session.elapsed,
                  ]),
                  builder: (context, _) {
                    final count = _stats.characterCount.value;
                    final stats = [
                      if (words && count != null)
                        context.l10n.diary.wordCount(count: count),
                      if (time)
                        TimeFormat.mediaDuration(
                          Duration(seconds: _session.elapsed.value),
                        ),
                    ];
                    return Text(
                      stats.join(' · '),
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: style.textMuted.tabular,
                    );
                  },
                );
              },
            ),
    );
  }

  Future<void> _enterEdit({bool focus = true}) async {
    final session = _session;
    final showKeyboard =
        focus && (session.isDraft || _editorController.bodyEndVisible);
    if (!await session.enterEdit() || !session.active) return;
    if (showKeyboard) _editorController.focusWhenReady();
  }

  Future<void> _saveAndExit() async {
    final session = _session;
    if (_busy) return;
    _navigating = true;
    final DiaryExitResult result;
    try {
      result = await _drain(session.saveAndExit);
    } finally {
      _navigating = false;
      if (mounted) _syncPopGuard();
    }
    if (!session.active || result == .cancelled) return;
    if (result == .failed) {
      toast.error(message: l10n.diary.saveFailed);
      return;
    }
    if (result == .saved) toast.success(message: l10n.diary.saved);
    _editorController.panel.hide();
  }

  Widget _buildBody(Diary diary) => DiaryEditorView(
    diary: diary,
    stats: _stats,
    metadata: _metadata,
    onOpenDiary: _openLinkedDiary,
    dateText: TimeFormat.anchorDate(diary.time),
  );

  Future<void> _openLinkedDiary(String id) async {
    if (_busy) return;
    if (id == _session.id) return;
    _navigating = true;
    final revision = _routeRevision;
    try {
      final target = await ref
          .read(diaryRepositoryProvider)
          .getDiaryByBusinessId(id);
      if (!mounted || revision != _routeRevision) return;
      if (target == null) {
        toast.error(message: context.l10n.diary.linkNotFound);
        return;
      }
      await _hopTo(target);
    } finally {
      _navigating = false;
      if (mounted) _syncPopGuard();
    }
  }

  Future<void> _hopTo(Diary target) async {
    if (!await _flushBeforeHop()) return;
    if (_hops.isEmpty) {
      final seedId = _session.id;
      if (seedId == null) return;
      _hops.reset(seedId);
    }
    _hops.current?.scrollY = _editorController.getScrollY();
    if (!mounted) return;
    _hops.push(target.id);
    await _showEntry(target, scrollY: 0);
  }

  Future<void> _goHistory(int delta) async {
    if (_busy) return;
    _navigating = true;
    final revision = _routeRevision;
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
        if (!mounted || revision != _routeRevision) return;
        if (target == null) {
          _hops.dropNext(delta);
          continue;
        }
        _hops.move(delta);
        await _showEntry(target, scrollY: entry.scrollY);
        return;
      }
    } finally {
      _navigating = false;
      if (mounted) _syncPopGuard();
    }
  }

  Future<bool> _flushBeforeHop() async {
    final session = _session;
    final revision = _routeRevision;
    final ok = await _drain(() => session.flush(leaving: true));
    if (!session.active || revision != _routeRevision) return false;
    if (!ok && !_editorController.recording.active) {
      toast.error(message: l10n.diary.saveFailed);
    }
    return ok;
  }

  Future<void> _showEntry(Diary target, {required double scrollY}) async {
    final revision = _routeRevision;
    _session.leaveEdit();
    setState(() => _hopTarget = target);
    await _session.showDocument(target, scrollY: scrollY);
    if (!mounted || revision != _routeRevision) return;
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
