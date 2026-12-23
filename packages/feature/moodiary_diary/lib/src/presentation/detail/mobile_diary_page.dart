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
  final _hops = HopHistory();
  bool _hopping = false;
  bool _selfReplace = false;
  int _routeRevision = 0;
  Diary? _hopTarget;

  final _scaffoldKey = GlobalKey<MScaffoldState>();
  final _editorController = MoodiaryEditorController();
  final _stats = DiaryEditorStats();

  @override
  void initState() {
    super.initState();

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
  void didUpdateWidget(covariant MobileDiaryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diaryId == widget.diaryId) return;
    final revision = ++_routeRevision;
    _session.invalidatePendingEdits();
    final self = _selfReplace;
    _selfReplace = false;
    final newId = widget.diaryId;
    if (newId == null) return;
    if (self) {
      _onDiaryChanged();
    } else {
      // A flush can update Riverpod state, so run it outside build.
      unawaited(Future.microtask(() => _applyExternalSwap(newId, revision)));
    }
  }

  void _onDiaryChanged() {
    _metadata.dispose();
    _session.dispose();
    _stats.activeHeading.value = -1;
    _startSession();
    if (_hopTarget case final target?) _session.noteContent(target.content);
  }

  Future<void> _applyExternalSwap(String id, int revision) async {
    if (!_session.active || revision != _routeRevision) return;
    await _editorController.flush();
    if (!_session.active || revision != _routeRevision) return;
    setState(() {
      _hops.reset(id);
      _hopTarget = null;
      _onDiaryChanged();
    });
    final target = await ref
        .read(diaryRepositoryProvider)
        .getDiaryByBusinessId(id);
    if (!_session.active ||
        widget.diaryId != id ||
        revision != _routeRevision ||
        target == null) {
      return;
    }
    setState(() => _hopTarget = target);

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
    return ListenableBuilder(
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
              if (diary != null && _session.editing) ...[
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
                  !_session.editing &&
                  DiaryType.fromValue(diary.type).isEditable)
                MIconButton(
                  tooltip: context.l10n.diary.edit,
                  icon: const Icon(LucideIcons.squarePen),
                  onPressed: _enterEdit,
                ),
              if (diary != null && !_session.editing) ...[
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
                    activeHeading: _stats.activeHeading,
                    onTap: (i) => _editorController.scrollToHeading(i),
                  ),
                ),
          body: body!,
        ),
      ),
    );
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
          valueListenable: _stats.characterCount,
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
          valueListenable: _session.elapsed,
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
    switch (_session.saveStatus) {
      case .saving:
        return Row(
          mainAxisSize: .min,
          children: [
            const MSpinner(size: MSpinner.xs),
            const SizedBox(width: 4),
            Text(context.l10n.diary.saving, style: typo.bodySmall.textMuted),
          ],
        );
      case .saved:
        return _pillSeg(
          LucideIcons.circleCheck,
          context.l10n.diary.saved,
          typo.bodySmall.textMuted,
        );
      case .failed:
        return _pillSeg(
          LucideIcons.circleAlert,
          context.l10n.diary.unsaved,
          typo.bodySmall.dangerText,
        );
      case .idle:
        return _pillSeg(
          LucideIcons.cloudCheck,
          context.l10n.diary.autoSaved,
          typo.bodySmall.textMuted,
        );
    }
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
    final result = await session.saveAndExit();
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
    statusBar: _session.editing ? _statusBar() : null,
  );

  Future<void> _openLinkedDiary(String id) async {
    if (_hopping) return;
    if (id == _session.id) return;
    _hopping = true;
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
      _hopping = false;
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
    if (_hopping) return;
    _hopping = true;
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
      _hopping = false;
    }
  }

  Future<bool> _flushBeforeHop() async {
    final session = _session;
    final revision = _routeRevision;
    final ok = await session.flush();
    if (!session.active || revision != _routeRevision) return false;
    if (!ok) toast.error(message: l10n.diary.saveFailed);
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
